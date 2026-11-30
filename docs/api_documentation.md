# Route Riot - API Documentation & Endpoint Specification

Route Riot provides a production-grade, modular RESTful API built on **FastAPI**, **SQLAlchemy 2.0**, and **Pydantic v2**.

- **Interactive Swagger UI**: [http://localhost:8000/docs](http://localhost:8000/docs) (or `http://localhost:8000/api/v1/docs`)
- **Alternative ReDoc**: [http://localhost:8000/redoc](http://localhost:8000/redoc)
- **OpenAPI Schema (JSON)**: [http://localhost:8000/openapi.json](http://localhost:8000/openapi.json)

> **Routing Note**: All endpoints are mounted at root level such as `/occupancy` and also under the versioned prefix `/api/v1/occupancy`.

---

## Section 1: System Health

### `GET /health`
Liveness and subsystem readiness probe for orchestrators, monitoring services, and health checks.

#### Request Example (cURL)
```bash
curl -X GET http://localhost:8000/health
```

#### Response (`200 OK`)
```json
{
  "status": "ok",
  "environment": "development",
  "version": "1.1.0",
  "timestamp": "2026-11-15T14:30:00.000000Z",
  "services": {
    "database": "connected",
    "ai_predictor": "ready"
  }
}
```

---

## Section 2: Occupancy Ingestion (Computer Vision / Edge)

### `POST /occupancy`
Receives structured passenger counting telemetries from edge nodes such as YOLO26n and ByteTrack video inference.
- **Backend Recalculation**: The backend recalculates `occupancy_percentage = (passenger_count / capacity) * 100.0` to prevent trusting unverified client numbers.
- **Single Latest State**: Upserts the single latest operational state for each `bus_id` in `latest_occupancy` table, which avoids polluting the database with duplicate historical frames.

#### Request Headers
- `Content-Type: application/json`

#### Request Body
```json
{
  "bus_id": "RR_BUS_01",
  "source": "YOLO_CAMERA",
  "passenger_count": 35,
  "capacity": 50,
  "occupancy_percentage": 70.0,
  "timestamp": "2026-11-15T14:30:00Z"
}
```

#### Field Validation Rules
| Field | Type | Validation | Description |
|---|---|---|---|
| `bus_id` | string | Required, non-empty | Unique transit bus code (e.g. `"RR_BUS_01"`) |
| `source` | string | Optional (default `"YOLO_CAMERA"`) | Telemetry origin tag |
| `passenger_count` | integer | Required, `>= 0` | Real-time passenger count |
| `capacity` | integer | Required, `> 0` | Bus licensed maximum capacity |
| `occupancy_percentage` | float | Optional, `>= 0.0` | Client estimate (recalculated by backend) |
| `timestamp` | string (ISO-8601) | Optional (defaults to UTC now) | Time of frame measurement |

#### Request Example (cURL)
```bash
curl -X POST http://localhost:8000/occupancy \
  -H "Content-Type: application/json" \
  -d '{
    "bus_id": "RR_BUS_01",
    "source": "YOLO_CAMERA",
    "passenger_count": 35,
    "capacity": 50,
    "occupancy_percentage": 70.0,
    "timestamp": "2026-11-15T14:30:00Z"
  }'
```

#### Response (`200 OK`)
```json
{
  "status": "success",
  "bus_id": "RR_BUS_01",
  "passenger_count": 35,
  "capacity": 50,
  "occupancy_percentage": 70.0,
  "occupancy_status": "MODERATE",
  "is_overcrowded": false,
  "recalculation_discrepancy": false,
  "source": "YOLO_CAMERA",
  "recorded_at": "2026-11-15T14:30:00.123456Z",
  "message": "Occupancy updated successfully for bus RR_BUS_01"
}
```

#### Crowding Classifications (`occupancy_status`)
- `LOW`: `< 50.0%`
- `MODERATE`: `50.0%` to `74.9%`
- `HIGH`: `75.0%` to `94.9%`
- `FULL`: `95.0%` to `100.0%`
- `OVERCROWDED`: `> 100.0%` (Crush load, flags `is_overcrowded: true`)

---

## Section 3: Fleet Operational Status

### `GET /bus-status`
Returns the real-time operational crowding status of all transit fleet buses.

#### Request Example (cURL)
```bash
curl -X GET http://localhost:8000/bus-status
```

#### Response (`200 OK`)
```json
[
  {
    "bus_id": "RR_BUS_01",
    "license_plate": "KA-01-EQ-9042",
    "model_name": "Volvo 9400 B11R",
    "route_code": "RR_ROUTE_TEST",
    "route_name": "Test Corridor Express",
    "capacity": 50,
    "passenger_count": 35,
    "occupancy_percentage": 70.0,
    "occupancy_status": "MODERATE",
    "is_overcrowded": false,
    "source": "YOLO_CAMERA",
    "bus_operational_status": "ACTIVE",
    "last_updated": "2026-11-15T14:30:00.123456Z"
  }
]
```

---

### `GET /bus-status/{bus_id}`
Returns the latest operational status for a single specific bus.

#### Request Example (cURL)
```bash
curl -X GET http://localhost:8000/bus-status/RR_BUS_01
```

#### Response (`200 OK`)
```json
{
  "bus_id": "RR_BUS_01",
  "license_plate": "KA-01-EQ-9042",
  "model_name": "Volvo 9400 B11R",
  "route_code": "RR_ROUTE_TEST",
  "route_name": "Test Corridor Express",
  "capacity": 50,
  "passenger_count": 35,
  "occupancy_percentage": 70.0,
  "occupancy_status": "MODERATE",
  "is_overcrowded": false,
  "source": "YOLO_CAMERA",
  "bus_operational_status": "ACTIVE",
  "last_updated": "2026-11-15T14:30:00.123456Z"
}
```

#### Error Response (`404 Not Found`)
```json
{
  "detail": "Bus with id 'RR_BUS_UNKNOWN' not found"
}
```

---

## Section 4: Crowding Prediction and Commuter Advice

### `POST /predict`
Generates time-series crowding forecasts and actionable transit recommendations over a configurable future horizon (1 to 24 hours).

#### Request Body
```json
{
  "bus_id": "RR_BUS_01",
  "horizon_hours": 4
}
```

#### Request Example (cURL)
```bash
curl -X POST http://localhost:8000/predict \
  -H "Content-Type: application/json" \
  -d '{
    "bus_id": "RR_BUS_01",
    "horizon_hours": 4
  }'
```

#### Response (`200 OK`)
```json
{
  "bus_id": "RR_BUS_01",
  "predicted_occupancy_percentage": 68.5,
  "predicted_status": "MODERATE",
  "confidence": 0.88,
  "horizon_hours": 4,
  "recommendation": "Moderate crowding expected. Boarding is comfortable; plenty of seats available.",
  "hourly_forecast": [
    {
      "target_hour": 15,
      "predicted_occupancy_percentage": 72.0,
      "status": "MODERATE",
      "confidence": 0.9,
      "recommendation": "Moderate crowding expected."
    },
    {
      "target_hour": 16,
      "predicted_occupancy_percentage": 82.5,
      "status": "HIGH",
      "confidence": 0.85,
      "recommendation": "High crowding expected. Consider boarding earlier or taking an alternative route."
    },
    {
      "target_hour": 17,
      "predicted_occupancy_percentage": 94.0,
      "status": "FULL",
      "confidence": 0.92,
      "recommendation": "Bus approaching full capacity. Standing room only."
    },
    {
      "target_hour": 18,
      "predicted_occupancy_percentage": 88.0,
      "status": "HIGH",
      "confidence": 0.87,
      "recommendation": "High crowding expected."
    }
  ],
  "model_version": "route-riot-forecaster-v1.0",
  "generated_at": "2026-11-15T14:30:00.123456Z"
}
```

---

## Section 5: Transit Corridors and Routes

### `GET /routes`
Retrieves all registered active transit lines alongside active bus counts.

#### Request Example (cURL)
```bash
curl -X GET http://localhost:8000/routes
```

#### Response (`200 OK`)
```json
[
  {
    "id": 1,
    "code": "RR_ROUTE_TEST",
    "name": "Test Corridor Express",
    "description": "Primary metropolitan commuter route connecting Terminal North to Downtown",
    "mode": "bus",
    "start_stop": "Terminal North",
    "end_stop": "Downtown Central Station",
    "total_stops": 12,
    "is_active": true,
    "active_buses_count": 1,
    "created_at": "2026-11-15T12:00:00Z"
  }
]
```

---

## Section 6: Fleet Analytics Summary

### `GET /analytics/summary`
Returns system-wide aggregated metrics including fleet average occupancy and crowd tier distributions.

#### Request Example (cURL)
```bash
curl -X GET http://localhost:8000/analytics/summary
```

#### Response (`200 OK`)
```json
{
  "total_active_buses": 1,
  "fleet_average_occupancy": 70.0,
  "system_crowd_level": "MODERATE",
  "total_routes": 1,
  "crowd_breakdown": {
    "LOW": 0,
    "MODERATE": 1,
    "HIGH": 0,
    "FULL": 0,
    "OVERCROWDED": 0
  },
  "most_crowded_bus": "RR_BUS_01",
  "least_crowded_bus": "RR_BUS_01",
  "generated_at": "2026-11-15T14:30:00.123456Z"
}
```

---

## Section 7: Future Physical Hardware Telemetry

### `POST /sensor-data`
Accepts physical IoT and hardware sensor readings (e.g. IR beam gates, Time-of-Flight sensors, ultrasonic door sensors).

> **Architectural Guardrail**: This endpoint is kept strictly decoupled from YOLO camera streams. It does not assume or require an ESP32 to be physically connected.

#### Request Body
```json
{
  "bus_id": "RR_BUS_01",
  "sensor_id": "IR_DOOR_GATE_A",
  "source_type": "IR_BEAM",
  "distance_measurement": 42.5,
  "timestamp": "2026-11-15T14:30:00Z",
  "device_status": "ACTIVE"
}
```

#### Field Validation Rules
| Field | Type | Validation | Description |
|---|---|---|---|
| `bus_id` | string | Required, non-empty | Target bus ID |
| `sensor_id` | string | Required, non-empty | Hardware MAC / sensor identifier |
| `source_type` | string | Required, non-empty | Sensor technology: `'IR_BEAM'`, `'TOF_SENSOR'`, `'ULTRASONIC'` |
| `distance_measurement` | float | Optional | Measured distance in cm |
| `timestamp` | string (ISO-8601) | Optional | Telemetry timestamp |
| `device_status` | string | Optional (default `"ACTIVE"`) | Status: `'ACTIVE'`, `'CALIBRATING'`, `'DEGRADED'` |

#### Request Example (cURL)
```bash
curl -X POST http://localhost:8000/sensor-data \
  -H "Content-Type: application/json" \
  -d '{
    "bus_id": "RR_BUS_01",
    "sensor_id": "IR_DOOR_GATE_A",
    "source_type": "IR_BEAM",
    "distance_measurement": 42.5,
    "timestamp": "2026-11-15T14:30:00Z",
    "device_status": "ACTIVE"
  }'
```

#### Response (`200 OK`)
```json
{
  "status": "success",
  "bus_id": "RR_BUS_01",
  "sensor_id": "IR_DOOR_GATE_A",
  "source_type": "IR_BEAM",
  "acknowledged_at": "2026-11-15T14:30:00.123456Z",
  "message": "Sensor telemetry acknowledged and recorded."
}
```

---

## Section 8: Error Handling and Validation Standards

The API standardizes error responses with structured JSON:

### Unprocessable Entity (`422 Validation Error`)
Triggered when request payload fails Pydantic schema validation (e.g. missing required field, negative passenger count, zero capacity).
```json
{
  "detail": [
    {
      "type": "greater_than",
      "loc": ["body", "capacity"],
      "msg": "Input should be greater than 0",
      "input": 0
    }
  ]
}
```

### Resource Not Found (`404 Not Found`)
```json
{
  "detail": "Bus with id 'RR_BUS_UNKNOWN' not found"
}
```
