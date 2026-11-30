# ROUTE RIOT — Dual VL53L0X Time-of-Flight Hardware Setup Guide

This guide provides complete instructions for wiring, configuring, compiling, and testing the physical **Dual STMicroelectronics VL53L0X Time-of-Flight (ToF)** passenger counting system on an **ESP32-WROOM-32** (38-pin Dev Module).

---

## 1. System Overview & Architecture

Route Riot utilizes a dual-sensor break-beam configuration to provide millisecond-accurate, direction-aware passenger boarding and alighting telemetry at transit vehicle doorways.

```
                  Doorway Top Header
       [ Sensor A: Outer ]     [ Sensor B: Inner ]
           (0x30, GPIO 18)         (0x31, GPIO 19)
                  |                       |
                  +-----------+-----------+
                              |
                         Shared I2C
                      (SDA:21, SCL:22)
                              |
                      [ ESP32-WROOM-32 ]
                              |
                        Wi-Fi (HTTP)
                              |
                    Route Riot Backend
               (POST /sensors/ingest, 8000)
```

- **Processor**: ESP32-WROOM-32 (Dual-core Tensilica Xtensa LX6, 240 MHz).
- **Sensors**: 2x STMicroelectronics VL53L0X Time-of-Flight Laser Ranging Sensors.
- **Protocol**: Single shared I2C bus (`SDA = GPIO 21`, `SCL = GPIO 22`) with dynamic address reassignment via hardware `XSHUT` pins (`GPIO 18` and `GPIO 19`).
- **Telemetry Protocol**: JSON over HTTP POST to `/sensors/ingest` with `X-API-KEY` authentication.

---

## 2. Complete Pinout & Wiring Table

Both VL53L0X sensors connect to the **same I2C bus** (`SDA:21`, `SCL:22`) but have **individual `XSHUT` control pins** so the ESP32 can boot and address them sequentially.

| Component | ESP32 Pin | Sensor Pin | Connection Details |
| :--- | :--- | :--- | :--- |
| **Power (VDD)** | `3.3V` | `VIN` | Connect to both sensors' `VIN` (regulated 3.3V, <100mA total) |
| **Ground (GND)** | `GND` | `GND` | Common ground shared with both sensors |
| **I2C Serial Data** | `GPIO 21` | `SDA` | Connect to both Sensor A and Sensor B `SDA` |
| **I2C Serial Clock** | `GPIO 22` | `SCL` | Connect to both Sensor A and Sensor B `SCL` |
| **Sensor A XSHUT** | `GPIO 18` | `XSHUT` (or `SHDN`) | **Sensor A (Outer Doorway)** shutdown control |
| **Sensor B XSHUT** | `GPIO 19` | `XSHUT` (or `SHDN`) | **Sensor B (Inner Cabin)** shutdown control |
| **Status Indicator** | `GPIO 2` | On-board LED | Blinks on boot, solid on Wi-Fi connection, flashes on event |
| **Door Switch (Opt)** | `GPIO 4` | Switch Signal | *Optional* Reed switch (Internal PULLUP, Active LOW). Defaults to `UNKNOWN` if not installed. |

> [!IMPORTANT]
> **No Door Switch Assumed**: If no magnetic switch is wired to GPIO 4, leave `HAS_PHYSICAL_DOOR_SWITCH` as `false`. The firmware will transmit `door_state: "UNKNOWN"`. Never leave floating inputs without pull-ups.

---

## 3. Dynamic I2C Address Allocation Sequence

STMicroelectronics VL53L0X sensors boot with a hardcoded factory I2C address of `0x29`. To operate two sensors on a single I2C bus without address collisions:

1. **Hard Reset**: Hold both `XSHUT` pins `LOW` (GPIO 18 & 19), forcing both sensors into hardware standby.
2. **Boot Sensor A**:
   - Drive `GPIO 18` (Sensor A `XSHUT`) `HIGH`. Keep Sensor B in shutdown.
   - Wait 10 ms for Sensor A boot completion.
   - Initialize Sensor A at default `0x29`.
   - Call `sensorA.setAddress(0x30)`. Sensor A now permanently listens at `0x30`.
3. **Boot Sensor B**:
   - Drive `GPIO 19` (Sensor B `XSHUT`) `HIGH`.
   - Wait 10 ms for Sensor B boot completion.
   - Initialize Sensor B at default `0x29`.
   - Call `sensorB.setAddress(0x31)`. Sensor B now permanently listens at `0x31`.
4. **Operation**: Both sensors stream ranging data concurrently over the single I2C bus with zero bus collisions.

---

## 4. Calibration Modes & Thresholds

The firmware includes a pre-configured toggle between tabletop bench demonstration and physical bus doorway installation:

```cpp
#define TABLETOP_CALIBRATION_MODE true
```

| Parameter | Tabletop Bench Mode (`true`) | Physical Bus Doorway Mode (`false`) | Purpose |
| :--- | :--- | :--- | :--- |
| `TRIGGER_DISTANCE_MM` | **300 mm** | **1300 mm** | Distance at or below which an object is detected |
| `RELEASE_DISTANCE_MM` | **380 mm** | **1450 mm** | Hysteresis threshold; object must clear this distance to release |
| `MIN_VALID_DISTANCE_MM` | **30 mm** | **40 mm** | Rejects optical noise / physical lens contamination |
| `MAX_VALID_DISTANCE_MM` | **800 mm** | **2100 mm** | Ceilings above this are treated as completely clear doorway |
| `CROSSING_TIMEOUT_MS` | **2500 ms** | **2500 ms** | Aborts crossing if person stands stationary in beam |
| `PASSAGE_DEBOUNCE_MS` | **350 ms** | **350 ms** | Suppresses trailing clothes / arm swing multi-counting |
| `SETTLE_DELAY_MS` | **150 ms** | **150 ms** | Stabilization window before re-arming the gate state machine |

---

## 5. Software & Toolchain Requirements

### Recommended Toolchain
- **Arduino IDE**: Version 2.3+ or **arduino-cli** v1.6.0+
- **ESP32 Board Package**: `esp32:esp32` version 4.0.0+ (by Espressif Systems)
- **Required Libraries**:
  - `Adafruit_VL53L0X` (v1.2.5+) by Adafruit
  - `Wire` (built-in ESP32 core)
  - `WiFi` (built-in ESP32 core)
  - `HTTPClient` (built-in ESP32 core)

### CLI Compilation Commands
```powershell
# 1. Compile production firmware
arduino-cli compile --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_production

# 2. Compile standalone diagnostic sketch
arduino-cli compile --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_diagnostic

# 3. Flash to ESP32 (replace COM3 with your actual serial port)
arduino-cli upload -p COM3 --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_production
```

---

## 6. Bidirectional State Machine Specification

The firmware executes a non-blocking 9-state finite state machine sampled at ~30 Hz:

```
[ GATE_IDLE ]
    |
    +---> Sensor A triggers first ---> [ GATE_A_FIRST ]
    |                                        |
    |                                        +---> Sensor B also triggers ---> [ GATE_BOTH_BOARDING ]
    |                                                                                   |
    |                                                                                   +---> Sensor A clears, B active ---> [ GATE_B_BOARDING ]
    |                                                                                                                             |
    |                                                                                                                             +---> Both clear ---> [ PASSENGER_IN (+1) ]
    |
    +---> Sensor B triggers first ---> [ GATE_B_FIRST ]
                                             |
                                             +---> Sensor A also triggers ---> [ GATE_BOTH_ALIGHTING ]
                                                                                        |
                                                                                        +---> Sensor B clears, A active ---> [ GATE_A_ALIGHTING ]
                                                                                                                                  |
                                                                                                                                  +---> Both clear ---> [ PASSENGER_OUT (-1) ]
```

### Safety Features
- **Reversals**: If a passenger triggers Sensor A, reaches `GATE_BOTH_BOARDING`, but turns around and steps back outside (Sensor B clears first, then Sensor A), the gate returns to `GATE_A_FIRST` then `GATE_IDLE` with **0 count delta**.
- **Stationary Suppression**: If any sensor remains blocked for `> 2500 ms`, the gate enters `GATE_STATIONARY`. No repeated counts are emitted while the person loiters in the doorway.
- **Simultaneous Ambiguous Trigger**: If both sensors trigger within the exact same sample tick from `GATE_IDLE`, the gate enters `GATE_AMBIGUOUS` and resets to `GATE_IDLE` upon clearance without counting.
- **Passage Debounce**: After any registered count, a 350 ms lockout window suppresses reflections or swinging arms.

---

## 7. Power Supply & Electrical Guidelines

1. **3.3V Power Rail**:
   - VL53L0X operates at 2.6V–3.5V. Connect to the ESP32 **3.3V** output pin (or a dedicated 3.3V AMS1117 regulator).
   - Do **NOT** connect 5V to the VL53L0X `VIN` pin unless your specific breakout module includes an on-board 5V-to-3.3V LDO regulator.
2. **I2C Bus Pullups**:
   - Most VL53L0X breakout boards include on-board 10kΩ pull-up resistors to 3.3V.
   - For wire runs exceeding 30 cm, add 4.7kΩ external pull-up resistors from `SDA` to `3.3V` and `SCL` to `3.3V`.
3. **Decoupling Capacitors**:
   - For automotive or noisy bus power environments, place a 100nF ceramic capacitor across `VIN` and `GND` directly at each sensor module header.
4. **Current Consumption**:
   - ESP32 Wi-Fi TX peak: ~250–350 mA.
   - Dual VL53L0X combined: ~40 mA continuous.
   - Ensure the micro-USB power source can deliver at least **1.0 A continuous at 5.0 V**.

---

## 8. Step-by-Step Bench Verification Protocol

Follow these steps for tomorrow's in-person physical hardware demonstration:

### Step 1: Physical Inspection & Continuity
1. Inspect wiring against Section 2 Pinout Table.
2. Verify Sensor A `XSHUT` is wired to **GPIO 18** and Sensor B `XSHUT` is wired to **GPIO 19**.
3. Plug ESP32 into workstation via USB cable.

### Step 2: Diagnostic Verification (Pre-Flight)
1. Open Arduino IDE or run `arduino-cli upload` with `hardware/esp32_dual_vl53l0x_diagnostic`.
2. Open Serial Monitor at **115200 baud**.
3. Verify the boot log shows:
   ```
   [I2C FOUND] Device responding at address 0x30 (Sensor A - Outer)
   [I2C FOUND] Device responding at address 0x31 (Sensor B - Inner)
   Total devices discovered: 2
   ```
4. Verify the live distance stream shows both sensors reading > 400 mm when clear.
5. Wave hand from Sensor A to Sensor B: Observe `[PASSAGE DETECTED] Boarding (+1)`.
6. Wave hand from Sensor B to Sensor A: Observe `[PASSAGE DETECTED] Alighting (-1)`.

### Step 3: Production Ingestion Setup
1. Open `hardware/esp32_dual_vl53l0x_production/secrets.h` (or copy from `secrets.example.h`):
   ```cpp
   #define SECRET_WIFI_SSID     "YOUR_WIFI_NAME"
   #define SECRET_WIFI_PASSWORD "YOUR_WIFI_PASSWORD"
   #define SECRET_BACKEND_HOST  "http://<YOUR_LAPTOP_IP>:8000"
   #define SECRET_INGEST_PATH   "/sensors/ingest"
   #define SECRET_SENSOR_API_KEY "ROUTE_RIOT_ESP32_SECRET_KEY_2026"
   #define SECRET_VEHICLE_ID    "BMTC_356C_VAJRA"
   #define SECRET_SENSOR_ID     "ESP32_TOF_DOOR_01"
   ```
2. Compile and upload `hardware/esp32_dual_vl53l0x_production`.

### Step 4: End-to-End Verification with Route Riot Admin App
1. Ensure the FastAPI backend is running: `http://localhost:8000/docs`.
2. Launch the **Route Riot Admin APK** on an Android tablet/phone or emulator.
3. Navigate to **Tab 5 ("Sensors")**:
   - Verify `ESP32_TOF_DOOR_01` shows **ONLINE** with active heartbeat.
   - Verify Sensor Type displays **DUAL_VL53L0X**.
   - Wave hand across sensors: verify **Live Doorway Telemetry** increments `Boardings` and updates `Headcount` instantly.
   - Inspect the CAN-Bus / Serial Ingestion Stream card to see real-time JSON packets.
