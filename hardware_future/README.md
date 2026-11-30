# Route Riot - Future Hardware Integration Architecture

This module specifies the hardware expansion roadmap, sensor topologies, and embedded IoT edge gateways designed to supplement or cross-validate computer vision passenger counting.

---

## 1. Hardware Architecture Overview

While Route Riot's primary edge counting utilizes optical computer vision camera streams, physical sensor arrays provide redundancy in adverse environmental conditions (e.g., blinding direct sunlight, total darkness, dense luggage obstruction).

```
                      +---------------------------------------+
                      |       Transit Vehicle Door Portal     |
                      +---------------------------------------+
                                          |
        +---------------------------------+---------------------------------+
        |                                 |                                 |
+-------------------+             +-------------------+             +-------------------+
|  Dual IR Break-   |             | 8x8 Matrix ToF    |             | Suspension Load   |
|   Beam Sensors    |             | (VL53L5CX) Sensor |             | Cells (Weight)    |
+-------------------+             +-------------------+             +-------------------+
        |                                 |                                 |
        +---------------------------------+---------------------------------+
                                          | [I2C / GPIO / CAN]
                                          v
                      +---------------------------------------+
                      |      ESP32-S3 / STM32 IoT Gateway     |
                      |   - Edge Debounce & State Machine     |
                      |   - Flash Storage (Dead Zone Buffer)  |
                      |   - Hardware Watchdog Timer           |
                      +---------------------------------------+
                                          | [Cellular LTE-M / Wi-Fi]
                                          | [HTTPS POST / MQTT]
                                          v
                      +---------------------------------------+
                      | Route Riot Backend (/api/v1/sensors)  |
                      +---------------------------------------+
```

---

## 2. Supported Sensor Topologies

### A. Dual Infrared (IR) Break-Beam Tripwires
- **Mounting**: Horizontal pairs positioned across the door vestibule at 1.1m height.
- **Directional Logic**: A two-state quadrature sequence determines boarding vs. alighting:
  - Beam A broken then Beam B broken $\rightarrow$ **PASSENGER_IN**
  - Beam B broken then Beam A broken $\rightarrow$ **PASSENGER_OUT**
- **Pros**: Low cost (< \$5), millisecond response time, zero privacy concerns.

### B. Time-of-Flight (ToF) Depth Imagers (e.g. VL53L5CX)
- **Mounting**: Downward-facing above the door lintel.
- **Resolution**: $8 \times 8$ multizone depth matrix measuring absolute distance.
- **Pros**: Immune to ambient ambient lighting variations, tracks height profiles to distinguish humans from backpacks or bicycles.

### C. Suspension Air-Spring / Strain Load Cells
- **Mounting**: Integrated with the vehicle suspension air bellows or axle strain gauges.
- **Logic**: Measures total vehicle gross weight. Headcount is estimated via:
  $$\Delta \text{Passengers} = \frac{\Delta \text{Vehicle Weight}}{\bar{W}_{\text{passenger}} \approx 72\text{ kg}}$$
- **Pros**: Tamper-proof, direct calibration of full passenger capacity percentage.

---

## 3. Communication Protocols

- **Transport**: HTTPS POST (REST) or MQTT over TLS 1.3.
- **Authentication**: Pre-shared hardware API key injected into secure element or `X-API-KEY` header.
- **Sync Cadence**: Instant push on door open/close events; 60-second heartbeat during transit.
- **Edge Buffering**: Up to 10,000 events stored in SPIFFS/LittleFS flash when vehicle traverses tunnels or poor cellular coverage areas.
