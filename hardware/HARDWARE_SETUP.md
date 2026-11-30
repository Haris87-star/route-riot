# ROUTE RIOT — Dual VL53L0X Hardware Setup, Wiring & Bench Testing Guide

**Target Hardware:** ESP32-WROOM-32 (38-Pin / 30-Pin Dev Module)  
**Sensors:** Two STMicroelectronics VL53L0X Time-of-Flight Sensors  
**Firmware Version:** Production v1.0.0 (`hardware/esp32_dual_vl53l0x_production/`)  
**Diagnostic Tool:** Bench Diagnostic v1.0.0 (`hardware/esp32_dual_vl53l0x_diagnostic/`)  
**Serial Monitor Baud Rate:** `115200` baud  

---

## 1. Hardware Architecture & Pinout Specifications

```
                       +------------------------+
                       |      ESP32 DevKit      |
                       |    (ESP32-WROOM-32)    |
                       +-----------+------------+
                                   |
         +-------------------------+-------------------------+
         |                         |                         |
         | (Shared I2C Bus)        | (Sensor A Control)      | (Sensor B Control)
         v                         v                         v
+-----------------+       +-----------------+       +-----------------+
|   I2C Bus       |       | GPIO 18 (XSHUT) |       | GPIO 19 (XSHUT) |
|   SDA = GPIO 21 |       | Target: 0x30    |       | Target: 0x31    |
|   SCL = GPIO 22 |       +--------+--------+       +--------+--------+
+--------+--------+                |                         |
         |                         v                         v
         +-----------------> [ Outer VL53L0X ]     [ Inner VL53L0X ]
         |                   (Door Threshold)       (Cabin Interior)
         +--------------------------^
```

### Complete Wiring Table

| ESP32 Pin | Sensor / Component | Sensor Pin | Signal Description | Wire Color Recommendation |
| :--- | :--- | :--- | :--- | :--- |
| **`3.3V`** | Sensor A & B | `VIN / VCC` | 3.3V DC Power Rail (< 120 mA total) | **Red** |
| **`GND`** | Sensor A & B | `GND` | Common Ground Reference | **Black** |
| **`GPIO 21`** | Sensor A & B | `SDA` | Shared I2C Serial Data line | **Blue** |
| **`GPIO 22`** | Sensor A & B | `SCL` | Shared I2C Serial Clock line | **Yellow** |
| **`GPIO 18`** | Sensor A (Outer) | `XSHUT` | Independent Shutdown & Reset Control | **Green** |
| **`GPIO 19`** | Sensor B (Inner) | `XSHUT` | Independent Shutdown & Reset Control | **Orange** |
| **`GPIO 2`** | On-board LED | — | Status / Passage / Keepalive LED indicator | Internal |
| **`GPIO 4`** | Magnetic Switch | `OUT` | Optional Door Open/Closed Switch (Active LOW) | **White** (Optional) |

> [!CAUTION]
> **Electrical Safety Invariant:** Do NOT power standard VL53L0X purple/blue breakout boards from 5V unless your specific breakout has an integrated 3.3V low-dropout (LDO) regulator and level-shifting FETs. Connecting raw 5V to the ESP32 GPIOs will damage the microcontroller's inputs. Always use the ESP32's **`3.3V`** pin for sensor VCC.

---

## 2. Dynamic Address Assignment Sequence (XSHUT Sequencing)

Both VL53L0X sensors boot from the factory with the identical default I2C address **`0x29`**. To operate both sensors simultaneously on the same I2C bus without address collisions, the firmware executes the following initialization sequence:

1. **Assert Reset on Both Sensors:**
   ```cpp
   digitalWrite(PIN_XSHUT_A, LOW); // Pull GPIO 18 LOW -> Sensor A shutdown
   digitalWrite(PIN_XSHUT_B, LOW); // Pull GPIO 19 LOW -> Sensor B shutdown
   delay(20);
   ```
2. **Boot & Configure Sensor A (Outer Door Threshold):**
   ```cpp
   digitalWrite(PIN_XSHUT_A, HIGH); // Release GPIO 18 -> Sensor A wakes up at 0x29
   delay(20);
   sensorA.begin(0x30, false, &Wire); // Assign dynamic address 0x30
   ```
3. **Boot & Configure Sensor B (Inner Cabin Threshold):**
   ```cpp
   digitalWrite(PIN_XSHUT_B, HIGH); // Release GPIO 19 -> Sensor B wakes up at 0x29
   delay(20);
   sensorB.begin(0x31, false, &Wire); // Assign dynamic address 0x31
   ```
4. **Result:**
   - Sensor A is permanently addressing at `0x30` until power-cycle.
   - Sensor B is permanently addressing at `0x31` until power-cycle.
   - Zero address collisions. Both sensors are polled independently at 50 Hz.

---

## 3. Required Software Libraries & Toolchain

The firmware has been verified against the installed ESP32 Arduino toolchain:

| Tool / Library | Verified Version | Installation Command / Location |
| :--- | :--- | :--- |
| **`esp32` Board Core** | `4.0.0` | `arduino-cli core install esp32:esp32` |
| **`Adafruit_VL53L0X`** | `1.2.5` | `arduino-cli lib install "Adafruit_VL53L0X"` |
| **`Adafruit BusIO`** | `1.17.4` | `arduino-cli lib install "Adafruit BusIO"` |
| **`Wire`, `WiFi`, `HTTPClient`**| Core Built-in | Included with ESP32 board package |

---

## 4. Firmware Compilation & Flashing Instructions

### Option A: Using `arduino-cli` (Command Line)

```powershell
# 1. Compile the Standalone Diagnostic Sketch (Bench Test)
arduino-cli compile --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_diagnostic

# 2. Upload Diagnostic Sketch to ESP32 (Replace COM3 with your actual port)
arduino-cli upload -p COM3 --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_diagnostic

# 3. Compile the Complete Production Gateway Firmware
arduino-cli compile --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_production

# 4. Upload Production Firmware to ESP32
arduino-cli upload -p COM3 --fqbn esp32:esp32:esp32 hardware/esp32_dual_vl53l0x_production
```

### Option B: Using Arduino IDE 2.x (Graphical Interface)

1. Open **Arduino IDE**.
2. Select **Tools > Board > esp32 > ESP32 Dev Module**.
3. Select **Tools > Port > COMx** (where your ESP32 CP2102 is connected).
4. Set **Tools > Upload Speed > 921600** (or 115200).
5. Open `hardware/esp32_dual_vl53l0x_production/esp32_dual_vl53l0x_production.ino`.
6. Click **Verify** (Checkmark) and then **Upload** (Arrow).
7. Open **Serial Monitor** at **115200 baud**.

---

## 5. Step-by-Step Bench Testing Protocol for Tomorrow

```mermaid
flowchart TD
    A["Step 1: Wire Sensors to ESP32 (GPIO 18, 19, 21, 22)"] --> B["Step 2: Flash esp32_dual_vl53l0x_diagnostic.ino"]
    B --> C{"Both 0x30 & 0x31 Found in I2C Scan?"}
    C -- No --> D["Check Wiring, SDA/SCL, GND, Pull-up resistors"]
    D --> B
    C -- Yes --> E["Step 3: Wave Hand A->B and B->A to Verify Crossing Logic"]
    E --> F["Step 4: Configure secrets.h with Wi-Fi & Backend Host"]
    F --> G["Step 5: Flash esp32_dual_vl53l0x_production.ino"]
    G --> H["Step 6: Open Admin App Tab 5 -> Verify 'ONLINE' Status"]
    H --> I["Step 7: Walk Through Gate -> Observe Live Commuter Sync"]
```

### Protocol Execution Details:

1. **Bench Diagnostics First:**
   - Flash `hardware/esp32_dual_vl53l0x_diagnostic/esp32_dual_vl53l0x_diagnostic.ino`.
   - Open Serial Monitor at `115200 baud`.
   - Confirm output shows:
     ```text
     --- I2C Bus Scan: Post-Initialization ---
       [I2C FOUND] Device responding at address 0x30 (Sensor A - Outer)
       [I2C FOUND] Device responding at address 0x31 (Sensor B - Inner)
     Total devices discovered: 2
     ```
   - Wave your hand from Sensor A to Sensor B: confirm `[TEST DETECTED] Boarding Passage (Outer A -> Inner B)!` is logged.
   - Wave your hand from Sensor B to Sensor A: confirm `[TEST DETECTED] Alighting Passage (Inner B -> Outer A)!` is logged.

2. **Secrets Configuration:**
   - In `hardware/esp32_dual_vl53l0x_production/secrets.h`:
     ```cpp
     #define SECRET_WIFI_SSID     "Your_Bench_Hotspot"
     #define SECRET_WIFI_PASSWORD "Your_Hotspot_Password"
     #define SECRET_BACKEND_HOST  "http://10.171.237.225:8000" // Your PC Wi-Fi IP
     ```

3. **Production Flashing:**
   - Flash `hardware/esp32_dual_vl53l0x_production/esp32_dual_vl53l0x_production.ino`.
   - Verify blue status LED is solid ON (Wi-Fi connected).
   - Verify periodic HUD line in Serial Monitor:
     ```text
     [HUD] A: 1820 mm [ ] | B: 1840 mm [ ] | State: IDLE            | Pax:   0 | Q:  0 | WiFi: ONLINE
     ```

4. **Admin Console Verification:**
   - Launch Route Riot Admin (`com.bmtc.routeriot.admin`).
   - Log in with 3-factor credentials.
   - Switch to **Tab 5 ("Sensors")**.
   - Confirm card `ESP32_TOF_DOOR_01` is marked **`ONLINE`** with **`PHYSICAL HARDWARE`** badge.

5. **Live Passage Test:**
   - Walk through doorway or pass hand across Sensor A then Sensor B.
   - Serial Monitor prints: `>>> PASSAGE CONFIRMED: PASSENGER_IN (+1) | New Headcount: 1 <<<`.
   - Admin Tab 5 increments `Boarding (+): 1` and `Reconciled Pax: 1`.
   - Route Riot Commuter app (`com.bmtc.routeriot.passenger`) immediately reflects the updated occupancy on the live radar and bus cards.

---

## 6. Directional Crossing State Machine Reference

```
+--------------------------------------------------------------------------------------------------+
|                               DIRECTIONAL STATE MACHINE MATRIX                                   |
+---------------------+-------------------+---------------------+------------------+---------------+
| Physical Action     | Sensor A (Outer)  | Sensor B (Inner)    | Transition State | Output Event  |
+---------------------+-------------------+---------------------+------------------+---------------+
| Resting Doorway     | Clear (>1450 mm)  | Clear (>1450 mm)    | `GATE_IDLE`      | None          |
| Boarding Step 1     | Trigger (≤1300 mm)| Clear (>1450 mm)    | `GATE_A_FIRST`   | None          |
| Boarding Step 2     | Trigger (≤1300 mm)| Trigger (≤1300 mm)  | `BOTH_BOARDING`  | None          |
| Boarding Step 3     | Clear (>1450 mm)  | Trigger (≤1300 mm)  | `B_BOARDING`     | None          |
| Boarding Complete   | Clear (>1450 mm)  | Clear (>1450 mm)    | `GATE_IDLE`      | `PASSENGER_IN`|
| Alighting Step 1    | Clear (>1450 mm)  | Trigger (≤1300 mm)  | `GATE_B_FIRST`   | None          |
| Alighting Step 2    | Trigger (≤1300 mm)| Trigger (≤1300 mm)  | `BOTH_ALIGHTING` | None          |
| Alighting Step 3    | Trigger (≤1300 mm)| Clear (>1450 mm)    | `GATE_A_ALIGHTING| None          |
| Alighting Complete  | Clear (>1450 mm)  | Clear (>1450 mm)    | `GATE_IDLE`      |`PASSENGER_OUT`|
| Step-in & Abort     | Trigger -> Clear  | Never Triggered     | Returns to `IDLE`| None          |
| Standing in Door    | Blocked > 2500ms  | Blocked > 2500ms    | `STATIONARY`     | Suppressed    |
| Ambiguous Wide Hit  | Trigger (A & B simultaneously)          | `AMBIGUOUS`      | Suppressed    |
+---------------------+-------------------+---------------------+------------------+---------------+
```

---

## 7. Troubleshooting Guide

| Issue / Error Log | Root Cause | Immediate Bench Solution |
| :--- | :--- | :--- |
| **`Failed to boot first VL53L0X`** | XSHUT pin wiring disconnected or cold solder joint on GPIO 18/19. | Verify jumper wire from GPIO 18 to Sensor A XSHUT. Verify common ground. |
| **`No I2C devices found on bus!`** | SDA / SCL lines swapped or missing 3.3V power. | Swap GPIO 21 and GPIO 22 jumper wires. Verify multimeter reads 3.3V at VCC. |
| **`Sensor B failed to respond at 0x31`** | Sensor A failed to release address 0x29 or Sensor B XSHUT pin is floating. | Verify GPIO 19 is connected to Sensor B XSHUT pin. Ensure Sensor B powers on only after Sensor A address is set. |
| **`HTTP 403 Forbidden`** | Sensor `X-API-KEY` does not match backend `SENSOR_API_KEY`. | In `secrets.h`, ensure `SECRET_SENSOR_API_KEY` matches `.env` (`ROUTE_RIOT_ESP32_SECRET_KEY_2026`). |
| **`WiFi Connection Timeout`** | Incorrect SSID/password or 5 GHz-only network. | ESP32 requires a 2.4 GHz Wi-Fi network. Enable 2.4 GHz on mobile hotspot. |
| **LED Flashing rapidly (5 Hz)** | Hardware initialization failure on one or both sensors. | Disconnect USB, inspect I2C wiring, reconnect, and run diagnostic sketch. |

---

## 8. Physical Hardware Acceptance Checklist (For Tomorrow's In-Person Test)

- [ ] Dual VL53L0X sensors connected to 3.3V, GND, GPIO 21 (SDA), GPIO 22 (SCL).
- [ ] Sensor A XSHUT connected to GPIO 18; Sensor B XSHUT connected to GPIO 19.
- [ ] Diagnostic sketch uploaded; Serial Monitor verifies discovery of `0x30` and `0x31`.
- [ ] Hand-waving test verifies `Outer A -> Inner B` increments boardings and `Inner B -> Outer A` increments alightings.
- [ ] Stationing hand in doorway for > 2.5s does NOT cause runaway increments.
- [ ] Hotspot credentials and backend IP entered in `secrets.h`.
- [ ] Production firmware uploaded; blue LED turns solid ON indicating Wi-Fi connected.
- [ ] Route Riot Admin Tab 5 verifies `ESP32_TOF_DOOR_01` is marked **`ONLINE`** under `PHYSICAL HARDWARE`.
- [ ] Full end-to-end boarding passage verified on live Commuter app.
