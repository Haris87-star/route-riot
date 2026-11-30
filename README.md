# Route Riot

> **Intelligent Public Transit Crowding Telemetry, Computer Vision Edge Counting, 6-Year BMTC Machine Learning Demand Forecasting & Flutter Mobile Client**

Route Riot provides transit agencies and everyday commuters with real-time visibility into transit congestion. By combining in-bus edge computer vision (YOLO26n + ByteTrack), 6-year historical BMTC time-series machine learning models (XGBoost), an asynchronous FastAPI backend, and a cross-platform Flutter passenger mobile application, Route Riot eliminates commuter uncertainty regarding vehicle crowding and route delays.

---

## System Architecture

```
route-riot/
│
├── backend/                  # FastAPI Asynchronous Core API & Database Services
│   ├── app/
│   │   ├── main.py           # Application entrypoint, CORS & OpenAPI documentation
│   │   ├── core/             # Configuration, logging & security settings
│   │   ├── api/endpoints/    # All 8 core endpoints (health, occupancy, bus-status, predict, routes, analytics, sensor-data)
│   │   ├── schemas/          # Pydantic v2 schemas with strict validation & recalculation
│   │   ├── models/           # SQLAlchemy 2.0 ORM models (Bus, Route, LatestOccupancy, LatestPrediction, SystemConfig)
│   │   ├── services/         # Domain services (Occupancy recalculation, ML prediction integration)
│   │   ├── repositories/     # Data access abstraction layer (BusRepository, RouteRepository, etc.)
│   │   └── database/         # SQLite engine & thread-safe SessionLocal
│   └── tests/                # 22 automated tests (endpoints, validation, recalculation, integration)
│
├── computer_vision/          # Edge Video Processing & Passenger Counting
│   ├── camera/               # IP camera stream manager (Android phone IP Webcam & RTSP)
│   ├── detection/            # YOLO26n person detection & CPU/GPU inference
│   ├── tracking/             # ByteTrack multi-object tracking
│   ├── counting/             # Instantaneous headcount & directional virtual counting lines
│   ├── occupancy/            # Capacity estimation & semantic crowd categorization
│   ├── client/               # Resilient background HTTP client with retry logic & duplicate suppression
│   ├── tests/                # 22 automated unit and integration tests
│   └── main.py               # Edge service live video pipeline with desktop overlay
│
├── machine_learning/         # 6-Year Historical BMTC Demand Forecasting Subsystem
│   ├── dataset/
│   │   ├── raw/              # Raw 6-year BMTC operational & ETM logs (2018–2023)
│   │   └── processed/        # Sanitized Parquet feature matrices
│   ├── preprocessing/        # DatasetInspector (Stage 1), DataCleaner (Stage 2), FeatureEngineer (Stage 4)
│   ├── training/             # Chronological split pipeline (Baseline vs Random Forest vs XGBoost)
│   ├── evaluation/           # MAE, RMSE, R2, residual diagnostics & route performance
│   ├── inference/            # TransitDemandPredictor with explicit availability guardrails
│   ├── artifacts/            # Serialized model (.joblib), preprocessor, input schema, metadata, plots
│   └── tests/                # 5 automated tests for inspection, cleaning, lags, and predictor
│
├── flutter_app/              # Complete 11-Screen Passenger Mobile Client (Material 3)
│   ├── lib/
│   │   ├── core/theme/       # Deep navy, white canvas, and semantic crowd level color system
│   │   ├── core/constants/   # Configurable API constants for Android emulator & LAN
│   │   ├── models/           # Pydantic-compatible Dart models (Bus, Route, Prediction, Analytics)
│   │   ├── services/         # Dio HTTP client & TransitRepository with offline fallback
│   │   ├── providers/        # Riverpod state management & health checks
│   │   ├── widgets/          # VehicleCard, CrowdGauge, OccupancyBadge, MainScaffold
│   │   ├── screens/          # All 11 screens (Splash, Onboarding, Home, Search, Occupancy,
│   │   │                     # Prediction, Alternatives, RouteDetail, Analytics, Settings, About)
│   │   └── main.dart         # GoRouter declarative navigation & theme configuration
│   └── test/                 # Widget & mounting tests
│
├── docs/                     # Architectural & Engineering Specifications
│   ├── architecture.md       # High-level architecture & data flow diagrams
│   ├── api_documentation.md  # Complete OpenAPI endpoint documentation with cURL examples
│   ├── bmtc_crowd_prediction_guide.md # 6-year BMTC modeling, feature matrix, & limitations
│   ├── data_dictionary.md    # Database entities & field constraints
│   └── setup_guide.md        # LAN IP setup for Android phone & laptop communication
│
├── scripts/                  # Developer setup and launcher utilities
└── docker-compose.yml        # Multi-container orchestration
```

---

## Quickstart Guide

### 1. Launch FastAPI Backend
```bash
cd route-riot
uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
```
- **Interactive Swagger Docs**: [http://localhost:8000/docs](http://localhost:8000/docs)
- **Health Check**: [http://localhost:8000/health](http://localhost:8000/health)

### 2. Run Backend & Machine Learning Tests (27 Tests)
```bash
python -m pytest backend/tests machine_learning/tests -v
```

### 3. Run Computer Vision Tests (22 Tests)
```bash
python computer_vision/tests/run_tests.py
```

### 4. Run Edge Camera Ingestion (Android Phone IP Webcam)
```bash
python computer_vision/main.py
```

### 5. Run Flutter Passenger Application
```bash
cd flutter_app
flutter pub get
flutter run -d chrome    # Or flutter run on Android Emulator / Device
```

---

## Commuter Policy Guarantee

Route Riot is built as a civic public transit intelligence platform. **Zero fees, zero subscriptions, and zero paywalls** are imposed on passengers. All occupancy information, crowd forecasts, and compatible alternative route recommendations are 100% free and accessible.
