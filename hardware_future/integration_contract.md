# Hardware & Edge Device Integration Contract

This document defines the interface specification between embedded hardware edge gateways (ESP32, VL53L5CX Time-of-Flight sensors) and the Route Riot backend ingestion service.

---

## 1. Hardware Pinout & Wiring Specifications

| Component | ESP32 Pin | Sensor Pin | Description |
| :--- | :--- | :--- | :--- |
| **Power** | `3.3V` | `VIN` | 3.3V DC Regulated Rail (< 150mA) |
| **Ground** | `GND` | `GND` | Common Ground Reference |
| **I2C Data** | `GPIO 21` | `SDA` | I2C Serial Data (4.7kΩ pullup) |
| **I2C Clock** | `GPIO 22` | `SCL` | I2C Serial Clock (4.7kΩ pullup) |
| **Sensor 1 XSHUT** | `GPIO 18` | `LPN / XSHUT` | Enable pin for Outer Doorway Sensor |
| **Sensor 2 XSHUT** | `GPIO 19` | `LPN / XSHUT` | Enable pin for Inner Cabin Sensor |
| **Door Switch** | `GPIO 4` | `OUT` | Magnetic Reed Switch (Active LOW with pullup) |
| **Status LED** | `GPIO 2` | `ANODE` | Integrated On-board LED indicator |

---

## 2. Sensor Responsibilities & Fusion Reconciliation Policy

1. **Optical Cabin Camera (YOLO26n + ByteTrack)**:
   - **Primary Role**: High-confidence absolute cabin passenger headcount.
   - **Measurement**: Panoramic passenger seat and aisle detection.
   - **Update Rate**: 1–2 Hz real-time synchronization.

2. **Doorway Time-of-Flight Break-Beam (ESP32 + VL53L5CX)**:
   - **Primary Role**: High-speed millisecond passage detection (entry vs exit).
   - **Measurement**: Z-distance threshold interruption (2100mm ceiling down to 1750mm head level).
   - **Update Rate**: Event-triggered on boarding/alighting.

3. **Reconciliation Invariant**:
   - Camera and ToF counts are **never blindly added together**.
   - The ToF sensor maintains an incremental doorway accumulator (`total_boardings - total_alightings`).
   - When bus doors close and bus leaves the transit bay (`speed > 5 km/h`), the cabin camera performs a ground-truth scan, synchronizing the authoritative headcount.

---

## 3. Ingestion Network Endpoints

- **Physical Sensor Ingestion**: `POST /sensors/ingest`
- **Simulated Hardware Testing**: `POST /sensors/simulate`
- **Hardware Status Monitoring**: `GET /sensors/status`
- **Content-Type**: `application/json`
- **Authentication**: `X-API-KEY: dev_sensor_secret_key_12345`

### Sample Request Payload
```json
{
  "sensor_id": "ESP32_TOF_DOOR_01",
  "bus_id": "BMTC_356C_VAJRA",
  "event_type": "PASSENGER_IN",
  "count_delta": 1,
  "current_headcount": 36,
  "confidence_score": 0.96,
  "distance_measurement_mm": 1250.0,
  "door_state": "OPEN",
  "is_simulated": false,
  "event_id": "ESP32_1732958000_104",
  "timestamp": "2026-11-30T05:30:00Z"
}
```

### Response Schema (`200 OK`)
```json
{
  "status": "success",
  "sensor_id": "ESP32_TOF_DOOR_01",
  "bus_id": "BMTC_356C_VAJRA",
  "event_type": "PASSENGER_IN",
  "is_simulated": false,
  "current_headcount": 36,
  "capacity": 55,
  "occupancy_percentage": 65.5,
  "occupancy_status": "MODERATE",
  "recorded_at": "2026-11-30T05:30:00.123456Z",
  "message": "Hardware event processed. Pax count: 36."
}
```
