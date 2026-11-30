# Route Riot - System Architecture & Engineering Blueprint

This document defines the high-level system architecture, component boundaries, and end-to-end data pipelines for **Route Riot**.

---

## Section 1: System Context and Overview

Route Riot is an end-to-end intelligent transit monitoring platform. It combines edge computer vision, physical IoT telemetry, time-series machine learning, and a mobile application to eliminate commuter uncertainty regarding vehicle crowding and route delays.

```mermaid
flowchart TB
    subgraph EdgeLayer["Edge Telemetry Layer"]
        CAM["CCTV / Door Cameras<br/>(RTSP / Video Feed)"] --> CV["Computer Vision Node<br/>(YOLO + ByteTrack)"]
        SENSORS["Hardware Sensors<br/>(IR Beam / ToF / Load Cells)"] --> GATEWAY["ESP32 / IoT Gateway"]
    end

    subgraph IngestionSec["Security & Ingestion"]
        CV -->|HTTPS POST + X-API-KEY| API_INGEST["FastAPI Ingest Gateway<br/>/api/v1/sensors/ingest"]
        GATEWAY -->|HTTPS POST + X-API-KEY| API_INGEST
    end

    subgraph BackendCore["Backend Core Platform (FastAPI)"]
        API_INGEST --> OCC_SVC["Occupancy Service"]
        OCC_SVC --> DB[(SQL Database<br/>SQLite / PostgreSQL)]
        OCC_SVC --> REDIS[(Redis Cache / Stream)]
        
        ROUTE_SVC["Route & Fleet Service"] --> DB
        ANALYTICS_SVC["Analytics Service"] --> DB
        PRED_SVC["Prediction Service"]
    end

    subgraph MLSys["Machine Learning Subsystem"]
        DB -.->|Historical Telemetry| ML_TRAIN["Training Pipeline<br/>(XGBoost / LightGBM)"]
        ML_TRAIN --> ARTIFACTS[("Model Artifacts<br/>.joblib")]
        ARTIFACTS --> ML_INFER["Inference Engine"]
        ML_INFER --> PRED_SVC
    end

    subgraph ClientLayer["Client & Consumer Applications"]
        FLUTTER["Flutter Mobile App<br/>(iOS, Android, Web)"]
        ADMIN["Web Admin Dashboard<br/>(Operations Console)"]
        
        FLUTTER -->|REST / WebSocket| BackendCore
        ADMIN -->|REST / WebSocket| BackendCore
    end
```

---

## Section 2: Component Boundaries and Responsibilities

| Subsystem | Primary Tech Stack | Core Responsibilities |
|---|---|---|
| **Backend Core** | FastAPI, SQLAlchemy 2.0, Pydantic V2, Uvicorn | Exposes REST APIs, enforces authentication, aggregates occupancy, manages route catalogs, and serves predictions. |
| **Computer Vision** | OpenCV, Ultralytics YOLO, Supervision | Decodes camera video frames at door portals, tracks passenger movement across crossing lines, and emits counting events. |
| **Machine Learning** | Pandas, Scikit-Learn, XGBoost, Joblib | Evaluates historical transit demand, extracts time-series features, trains gradient boosting regressors, and forecasts future crowding. |
| **Mobile Application** | Flutter (Dart), Provider, Material 3, fl_chart | Cross-platform client displaying live route telemetry, vehicle crowding gauges, and forecasted rush-hour graphs. |
| **Hardware Future** | Embedded C++ / MicroPython, ESP32, ToF | Redundant sensor arrays (IR break-beams, weight load cells) for harsh optical environments. |

---

## Section 3: Data Flow Pipelines

### Real-Time Occupancy Telemetry Pipeline
- Step A: A commuter crosses the virtual door line on a transit vehicle.
- Step B: The **Computer Vision** module identifies the bounding box, assigns a tracking ID via ByteTrack, and detects line crossing direction ($A \to B$).
- Step C: An event payload with `event_type: PASSENGER_IN` and `count_delta: +1` is dispatched via HTTP POST to `/api/v1/sensors/ingest`.
- Step D: The **Backend** validates the `X-API-KEY`, loads current vehicle state, increments headcount, calculates new `capacity_percentage`, classifies the crowding level (`LOW`, `MODERATE`, `HIGH`, `FULL`), and records an immutable log in `occupancy_logs`.
- Step E: Connected **Flutter clients** receive updated capacity levels upon polling or WebSocket push.

### Machine Learning Forecasting Pipeline
- Step A: Historical occupancy snapshots are aggregated across 15-minute intervals.
- Step B: Temporal features (`hour_of_day`, `day_of_week`, `is_holiday`, lag metrics) are engineered.
- Step C: The gradient boosted regressor outputs predicted passenger volume and confidence intervals.
- Step D: The `/api/v1/prediction/route/{route_id}` endpoint returns forecasted crowding across a 6-24 hour window.
- Step E: The **Flutter app** plots these predictions as an interactive hourly chart to guide passenger departure decisions.

---

## Section 4: Security and Compliance Architecture

- **Edge Security**: Sensor and CV nodes communicate over TLS with cryptographically random API keys (`X-API-KEY`).
- **Data Protection**: Optical video streams are processed in memory at the edge, and raw passenger faces and video frames are **never** transmitted to the cloud or saved to disk.
- **Access Control**: Administrative operations and configuration endpoints require JWT bearer tokens with role-based access control (RBAC).
