# Route Riot - Data Dictionary & Schema Specification

This document provides formal definitions for all entities, data types, constraints, and enumerations within the Route Riot database.

---

## Section 1: Enumerations and Value Domains

### `OccupancyLevel`
Categorization of vehicle crowding based on capacity percentage:
- `LOW`: $< 50.0\%$ capacity. Seating widely available.
- `MODERATE`: $50.0\% - 74.9\%$ capacity. Most seats occupied, standing room comfortable.
- `HIGH`: $75.0\% - 94.9\%$ capacity. Limited seats, active standing room.
- `FULL`: $\ge 95.0\%$ capacity. Crush load / maximum capacity.

### `TransitMode`
- `bus`: Standard or articulated municipal bus.
- `train`: Heavy rail metro, subway, or commuter train.
- `tram`: Light rail or streetcar.

### `SensorEventType`
- `PASSENGER_IN`: Commuter entered through a monitored doorway (`count_delta = +1`).
- `PASSENGER_OUT`: Commuter exited through a monitored doorway (`count_delta = -1`).
- `SNAPSHOT`: Direct absolute headcount reported by full-frame detector.
- `HEARTBEAT`: Periodic edge hardware liveness beacon.

---

## Section 2: Relational Database Tables

### Table: `routes`
Represents an official transit line or service corridor.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Unique database ID |
| `code` | `VARCHAR(32)` | `UNIQUE, NOT NULL, INDEX` | Public line code (e.g., "M104", "RED-LINE") |
| `name` | `VARCHAR(128)` | `NOT NULL` | Full display name |
| `description`| `VARCHAR(255)` | `NULLABLE` | Route summary |
| `mode` | `VARCHAR(32)` | `NOT NULL, DEFAULT 'bus'` | Transit mode |
| `color_hex` | `VARCHAR(7)` | `NOT NULL, DEFAULT '#1E88E5'`| Hex color code for UI rendering |
| `is_active` | `BOOLEAN` | `NOT NULL, DEFAULT TRUE` | Active service flag |
| `created_at` | `TIMESTAMP` | `NOT NULL, UTC` | Record creation timestamp |
| `updated_at` | `TIMESTAMP` | `NOT NULL, UTC` | Record modification timestamp |

---

### Table: `stops`
Represents a geographic boarding/alighting station.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Unique database ID |
| `code` | `VARCHAR(32)` | `UNIQUE, NOT NULL, INDEX` | Station identifier (e.g., "ST-01") |
| `name` | `VARCHAR(128)` | `NOT NULL` | Station display name |
| `latitude` | `FLOAT` | `NOT NULL` | WGS84 latitude coordinate |
| `longitude` | `FLOAT` | `NOT NULL` | WGS84 longitude coordinate |
| `created_at` | `TIMESTAMP` | `NOT NULL, UTC` | Record creation timestamp |
| `updated_at` | `TIMESTAMP` | `NOT NULL, UTC` | Record modification timestamp |

---

### Table: `route_stops`
Many-to-Many junction table defining the sequence of stops on a route.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Unique junction ID |
| `route_id` | `INTEGER` | `FOREIGN KEY(routes.id), CASCADE`| Parent route |
| `stop_id` | `INTEGER` | `FOREIGN KEY(stops.id), CASCADE` | Target stop |
| `sequence_order` | `INTEGER` | `NOT NULL` | Station order along route (1, 2, 3...) |
| `estimated_dwell_seconds` | `INTEGER` | `NOT NULL, DEFAULT 30` | Expected door dwell duration |

---

### Table: `vehicles`
Represents a physical transit vehicle operating in the fleet.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Unique vehicle ID |
| `identifier` | `VARCHAR(64)` | `UNIQUE, NOT NULL, INDEX` | Fleet number (e.g., "BUS-8042") |
| `license_plate`| `VARCHAR(32)` | `NULLABLE` | Official vehicle registration |
| `capacity_total`| `INTEGER` | `NOT NULL, DEFAULT 60` | Max legal passenger capacity |
| `capacity_seated`| `INTEGER` | `NOT NULL, DEFAULT 40` | Seated passenger limit |
| `capacity_standing`| `INTEGER` | `NOT NULL, DEFAULT 20` | Standing passenger limit |
| `vehicle_type` | `VARCHAR(32)` | `NOT NULL` | Bus class or rail car model |
| `status` | `VARCHAR(32)` | `NOT NULL, DEFAULT 'active'` | Operational status |
| `route_id` | `INTEGER` | `FOREIGN KEY(routes.id), SET NULL`| Currently assigned route |

---

### Table: `occupancy_logs`
Chronological time-series snapshots of passenger counts and capacity states.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Log entry ID |
| `vehicle_id` | `INTEGER` | `FOREIGN KEY(vehicles.id), INDEX` | Target vehicle |
| `passenger_count`| `INTEGER` | `NOT NULL` | Current passenger headcount |
| `capacity_percentage`| `FLOAT` | `NOT NULL` | Percentage of total capacity ($0.0 - 100.0+$) |
| `status` | `VARCHAR(32)` | `NOT NULL` | Semantic level: `LOW`, `MODERATE`, `HIGH`, `FULL` |
| `source` | `VARCHAR(32)` | `NOT NULL` | Source: `camera_cv`, `sensor_apc`, `manual` |
| `recorded_at`| `TIMESTAMP` | `NOT NULL, INDEX, UTC` | Timestamp of measurement |

---

### Table: `sensor_events`
Audit log of individual ingress/egress passages reported by edge detectors.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY, AUTO_INCREMENT` | Event sequence ID |
| `sensor_id` | `VARCHAR(64)` | `NOT NULL, INDEX` | Edge sensor MAC / hardware ID |
| `vehicle_id` | `INTEGER` | `FOREIGN KEY(vehicles.id)` | Vehicle on which event occurred |
| `event_type` | `VARCHAR(32)` | `NOT NULL` | `PASSENGER_IN`, `PASSENGER_OUT`, `HEARTBEAT` |
| `count_delta` | `INTEGER` | `NOT NULL, DEFAULT 0` | Change in headcount (+1 or -1) |
| `confidence_score`| `FLOAT` | `NULLABLE` | Optical detection confidence ($0.0 - 1.0$) |
| `raw_payload` | `TEXT` | `NULLABLE` | Diagnostic edge metadata |
| `timestamp` | `TIMESTAMP` | `NOT NULL, INDEX, UTC` | Edge event timestamp |
