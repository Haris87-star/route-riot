# Hardware & Edge Device Integration Contract

This document defines the interface specification between embedded hardware edge gateways (ESP32, Raspberry Pi, APC sensors) and the Route Riot backend ingestion service.

---

## 1. Network Endpoint & Security

- **Target URL**: `POST /api/v1/sensors/ingest`
- **Content-Type**: `application/json`
- **Authentication**: All requests **MUST** supply the pre-shared secret key in the HTTP header:
  ```http
  X-API-KEY: <SENSOR_INGEST_API_KEY>
  ```
- **TLS Requirement**: Production hardware units **MUST** enforce TLS 1.2 or TLS 1.3 with valid certificate validation.

---

## 2. Ingestion Request Schema

The edge device must transmit a JSON payload matching the following specification:

```json
{
  "sensor_id": "string",
  "vehicle_id": "integer",
  "event_type": "string",
  "count_delta": "integer",
  "current_passenger_count": "integer | null",
  "confidence_score": "number | null",
  "metadata": "object",
  "timestamp": "string (ISO 8601 UTC)"
}
```

### Field Definitions

| Field | Type | Required | Description |
| :--- | :--- | :--- | :--- |
| `sensor_id` | `string` | **Yes** | Unique identifier (e.g., `ESP32-BUS8042-DOOR1`, `MAC-A4:CF:12:89:BC`) |
| `vehicle_id` | `integer` | **Yes** | Foreign key linking event to the database vehicle record |
| `event_type` | `string` | **Yes** | One of: `PASSENGER_IN`, `PASSENGER_OUT`, `SNAPSHOT`, `HEARTBEAT` |
| `count_delta` | `integer` | **Yes** | `+1` for boarding, `-1` for alighting, `0` for status updates |
| `current_passenger_count` | `integer` | No | Absolute headcount if hardware maintains internal accumulator |
| `confidence_score` | `float` | No | Value between `0.0` and `1.0` indicating sensor detection confidence |
| `metadata` | `object` | No | Diagnostic properties (battery voltage, door status, temperature) |
| `timestamp` | `string` | No | ISO 8601 UTC timestamp (`YYYY-MM-DDTHH:MM:SSZ`) |

---

## 3. Sample Ingestion Payloads

### A. Passenger Boarding Event
```json
{
  "sensor_id": "IR-BEAM-BUS8042-F1",
  "vehicle_id": 1,
  "event_type": "PASSENGER_IN",
  "count_delta": 1,
  "confidence_score": 0.98,
  "metadata": {
    "door_state": "OPEN",
    "gate_dwell_ms": 340
  },
  "timestamp": "2026-11-15T10:15:30Z"
}
```

### B. Periodic Heartbeat & Diagnostic
```json
{
  "sensor_id": "ESP32-GATEWAY-01",
  "vehicle_id": 1,
  "event_type": "HEARTBEAT",
  "count_delta": 0,
  "confidence_score": 1.0,
  "metadata": {
    "battery_mv": 12450,
    "cellular_rssi": -68,
    "uptime_seconds": 86400
  },
  "timestamp": "2026-11-15T10:16:00Z"
}
```

---

## 4. Response Codes & Handling

| HTTP Status | Meaning | Hardware Action |
| :--- | :--- | :--- |
| `200 OK` | Event recorded, occupancy updated | Pop event from edge queue/flash buffer |
| `400 Bad Request` | Malformed JSON or invalid schema | Discard event, log error |
| `403 Forbidden` | Invalid `X-API-KEY` | Halt transmission, flash red diagnostic LED |
| `404 Not Found` | Unknown `vehicle_id` | Check vehicle assignment configuration |
| `500+ Error / Timeout`| Backend unavailable | Buffer event to SPIFFS/SD card and retry with exponential backoff |

### Successful Response Format (`200 OK`)
```json
{
  "success": true,
  "event_id": 1042,
  "vehicle_id": 1,
  "updated_passenger_count": 23,
  "capacity_percentage": 38.3,
  "status": "LOW",
  "message": "Event processed successfully. Current load: 23/60"
}
```
