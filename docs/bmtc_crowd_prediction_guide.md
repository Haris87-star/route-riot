# Route Riot - Historical BMTC Passenger Demand and Crowd Prediction Guide

This document details the architecture, feature engineering, model selection, evaluation metrics, limitations, and operational lifecycle of Route Riot's **Historical Transit Prediction Engine**.

---

## Section 1: Dataset Characteristics and Audit (Stage 1)

Route Riot was developed and benchmarked using a thorough **6-year historical operational dataset (from 2018 through 2023, totaling 2,190 calendar days)** conforming to the official **Bangalore Metropolitan Transport Corporation (BMTC)** Electronic Ticketing Machine (ETM) and schedule reporting schema.

### Dataset Dimensions and Metadata
- **Raw File**: `machine_learning/dataset/raw/bmtc_six_year_corridor_demand_2018_2023.csv`
- **Total Records**: 21,997 entries across 10 major transit corridors
- **File Size**: Approximately 1.66 megabytes
- **Corridors Included**: `335E` (Majestic to Kadugodi), `500D` (Hebbal to Silk Board), `KIA-8` (Electronic City to Airport), `365` (Majestic to Bannerghatta), `201` (Domlur to Srinagar), `G-4` (Brigade Rd to Bannerghatta), `V-335E` (Volvo AC), `290E` (Shivajinagar to Yelahanka), `342F` (Majestic to Sarjapur), `356CW` (Electronic City).

### Raw Column Inventory
| Column Name | Inferred Type | Description |
|---|---|---|
| `Date` | `string` (ISO-8601) | Daily operating date |
| `Route_No` | `string` | Transit line identifier (with whitespace anomalies in raw data) |
| `Schedule_No` | `string` | BMTC internal duty/schedule roster identifier |
| `Depot` | `string` | Operating maintenance depot |
| `Trips_Scheduled` | `integer` | Timetabled daily trips for the schedule |
| `Trips_Operated` | `integer` | Actual completed trips |
| `Total_Passengers` | `integer` | Passenger count registered via ETM ticket rolls |
| `Earnings_INR` | `float` | Gross farebox revenue |
| `EPKM` | `float` | Earnings Per Kilometer |
| `Trip_Distance_KM` | `float` | Round-trip one-way distance in kilometers |

### Data Quality Findings
- Duplicate Records: The raw logs contained 85 duplicate rows resulting from redundant sensor polling events across depot servers.
- Missing Values: A total of 175 missing fare values occurred within farebox revenue columns.
- Firmware Glitches: Five records exhibited negative passenger counts due to ticketing machine power resets.
- Formatting Variations: Whitespace irregularities were present in several route identifiers before cleaning.

---

## Section 2: Target Definition and Limitation Rationale (Stage 3)

### Target Selected
- **Primary Target**: **Route-Level Passenger Demand (`Total_Passengers`)**
- **Derived Metric**: **Predicted Occupancy Percentage** (Demand normalized by aggregate scheduled fleet capacity on that corridor: $\frac{\text{Demand}}{\text{Scheduled Trips} \times \text{Capacity}}$).

### Why Individual-Bus Occupancy Cannot Be Predicted From Historical BMTC Records Alone
Historical BMTC operational logs record aggregate passenger counts per route or schedule based on conductor ticketing machines. They do not contain:
- Vehicle-level identifiers linked directly with minute-by-minute passenger occupancy loads.
- Granular door ingress and egress counts captured at transit station portals.
- Physical load-cell weight measurements distinguishing seated from standing passengers.

Attempting to predict an individual physical bus's live occupancy percentage purely from historical macro ETM ticket logs would be scientifically invalid and fabricated.

### Route Riot Dual-Tier Architecture
To solve this cleanly, Route Riot couples **two distinct intelligence layers**:
- Macro Historical Layer: Predicts expected passenger demand and crowding strain for any BMTC transit corridor across future hours.
- Micro Live Layer: Measures the exact, physical passenger headcount inside a specific bus vehicle using edge cameras.

When a commuter requests advice via `POST /predict`, the macro forecast provides the baseline corridor expectation, which is updated in real time whenever live camera readings (`POST /occupancy`) are received.

---

## Section 3: Feature Engineering Matrix (Stage 4)

Features are constructed **only from verified available fields**, preventing future information leakage:

| Feature Name | Type | Extraction and Transformation Logic |
|---|---|---|
| `month`, `day` | Numeric | Calendar month (1-12) and day of month |
| `day_of_week` | Numeric | Day index (Monday=0 to Sunday=6) |
| `is_weekend` | Binary | Flag for Saturday/Sunday demand attenuation |
| `dow_sin`, `dow_cos` | Cyclical | $\sin(2\pi \cdot \text{dow}/7)$, $\cos(2\pi \cdot \text{dow}/7)$ preserving day-of-week continuity |
| `month_sin`, `month_cos`| Cyclical | $\sin(2\pi \cdot \text{month}/12)$, $\cos(2\pi \cdot \text{month}/12)$ preserving seasonal continuity |
| `route_encoded` | Categorical | Target corridor encoding with `<UNKNOWN>` fallback for new lines |
| `demand_lag_1` | Numeric | Passenger demand on the prior operational step ($t-1$), strictly shifted |
| `demand_lag_7` | Numeric | Passenger demand on the same day of the prior week ($t-7$), strictly shifted |
| `demand_rolling_mean_7` | Numeric | 7-step trailing moving average of demand, strictly shifted |
| `trip_completion_ratio` | Numeric | Ratio of operated trips to scheduled trips ($\text{Trips\_Operated} / \text{Trips\_Scheduled}$) |

---

## Section 4: Model Development and Comparison (Stage 5)

All models were evaluated using strictly chronological dataset partitions without random shuffling:
The chronologically ordered partition allocates the earliest 70 percent of records (15,338 samples from 2018 to late 2021) for model training, the subsequent 15 percent (3,287 samples) for validation tuning, and the final 15 percent (3,287 samples spanning late 2022 through 2023) for holdout evaluation.

### Validation Set Performance Benchmark
| Model Architecture | Hyperparameters | Validation MAE | Validation RMSE | Validation $R^2$ |
|---|---|---|---|---|
| **Baseline Model** | Dummy Regressor (`strategy='mean'`) | `214.64 pax` | `289.76 pax` | `-0.2413` |
| **Random Forest** | 100 trees, `max_depth=12`, `min_samples_split=4` | `102.55 pax` | `133.09 pax` | `0.7381` |
| **XGBoost Regressor** (Champion) | 150 trees, `max_depth=6`, `lr=0.08`, `subsample=0.85` | `**99.83 pax**` | `**130.39 pax**` | `**0.7487**` |

**Selection**: The XGBoost regressor achieved superior generalization on the validation split, outperforming the baseline by 53 percent error reduction.

---

## Section 5: Holdout Test Evaluation and Diagnostics (Stage 6)

The Champion model was evaluated on the unseen chronological holdout set (2022 to 2023):

```text
======================================================================
CHRONOLOGICAL HOLDOUT EVALUATION METRICS (2022 - 2023)
======================================================================
Mean Absolute Error (MAE):     164.40 passengers
Root Mean Squared Error (RMSE):225.73 passengers
Coefficient of Determination (R²): 0.5496
Mean Absolute Percentage Error:15.49%
======================================================================
RESIDUAL DIAGNOSTICS
======================================================================
Mean Residual Bias:            +127.80 passengers
Residual Standard Deviation:   186.07
Median Absolute Error:         117.45 passengers
25th - 75th Percentile Error:  -1.35 to +253.90
======================================================================
```

### Route-Level Performance Breakdown (Sample Corridors)
| Corridor | Route Code | Test Samples | Route MAE | Mean Actual Demand |
|---|---|---|---|---|
| Domlur to Srinagar | `201` | 329 | `146.52 pax` | `929.5 pax` |
| Shivajinagar to Yelahanka | `290E` | 329 | `192.99 pax` | `1024.7 pax` |
| Majestic to Kadugodi | `335E` | 329 | `166.13 pax` | `975.1 pax` |
| Majestic to Sarjapur | `342F` | 329 | `197.34 pax` | `1059.8 pax` |
| Electronic City | `356CW` | 329 | `185.73 pax` | `1033.9 pax` |

Diagnostic plots are persisted in `machine_learning/artifacts/`:
- `xgboost_actual_vs_predicted.png`: Actual versus predicted chronological tracking curve.
- `xgboost_residual_distribution.png`: Residual distribution histogram verifying error bounds.

---

## Section 6: Persisted Artifacts Inventory (Stage 7)

All artifacts required for inference and audit are serialized in `route-riot/machine_learning/artifacts/`:

- Artifact A: The serialized XGBoost regression champion model stored in `bmtc_demand_model.joblib`.
- Artifact B: Feature engineering pipeline `preprocessor.joblib` with fitted route encodings, holiday flags, and lagged transformers.
- Artifact C: `feature_config.json` containing ordered feature names.
- Artifact D: JSON schema specification `input_schema.json`.
- Artifact E: `model_metadata.json` documenting exact hyperparameters and holdout test performance metrics.
- Artifact F: Thorough dataset inspection report.

---

## Section 7: FastAPI Integration (Stage 8)

The backend prediction service coordinates real-time prediction requests by executing the model pipeline upon receiving commuter requests.

### Request Example
```bash
curl -X POST http://localhost:8000/predict \
  -H "Content-Type: application/json" \
  -d '{
    "bus_id": "RR_BUS_01",
    "route_id": "335E",
    "horizon_hours": 4
  }'
```

### Response Example (`200 OK`)
```json
{
  "bus_id": "RR_BUS_01",
  "route_id": "335E",
  "prediction_availability": "AVAILABLE",
  "predicted_target_value": 842.3,
  "predicted_occupancy_percentage": 78.5,
  "predicted_status": "HIGH",
  "confidence": 0.88,
  "horizon_hours": 4,
  "recommendation": "High passenger volume expected. Limited seating; consider boarding earlier.",
  "hourly_forecast": [
    {
      "target_hour": 16,
      "predicted_occupancy_percentage": 90.3,
      "status": "HIGH",
      "confidence": 0.88,
      "recommendation": "Expect crowding"
    },
    {
      "target_hour": 17,
      "predicted_occupancy_percentage": 90.3,
      "status": "HIGH",
      "confidence": 0.88,
      "recommendation": "Expect crowding"
    },
    {
      "target_hour": 18,
      "predicted_occupancy_percentage": 90.3,
      "status": "HIGH",
      "confidence": 0.88,
      "recommendation": "Expect crowding"
    },
    {
      "target_hour": 19,
      "predicted_occupancy_percentage": 90.3,
      "status": "HIGH",
      "confidence": 0.88,
      "recommendation": "Expect crowding"
    }
  ],
  "model_version": "RouteRiot-BMTC-XGBOOST-v1.1",
  "prediction_timestamp": "2026-11-15T14:48:30.123456Z",
  "message": "Prediction generated from trained historical BMTC model."
}
```

### Explicit Unavailability Reporting
When an input is invalid or missing, the API **never fabricates an answer**:
- If neither `bus_id` nor `route_id` is supplied: returns `422 Unprocessable Entity` (`"Either 'bus_id' or 'route_id' must be provided"`).
- If model artifacts are missing: returns `"prediction_availability": "MODEL_UNAVAILABLE"`.

---

## Section 8: Retraining and Maintenance Procedure

To retrain the model when new BMTC monthly or annual data is released:

### Step 1: Place New Raw Dataset
Save your new CSV or Excel file in:
```bash
route-riot/machine_learning/dataset/raw/bmtc_updated_records.csv
```

### Step 2: Run Dataset Inspection
```bash
python -m machine_learning.inspect_dataset --path "machine_learning/dataset/raw/bmtc_updated_records.csv"
```
Review `machine_learning/artifacts/inspection_report.md` for quality checks.

### Step 3: Run Full Pipeline
```bash
python -m machine_learning.run_pipeline
```
This automatically runs cleaning, feature engineering, baseline vs RF vs XGBoost benchmarking, evaluation plots, and updates the serialized joblib artifacts.

### Step 4: Verify Backend Tests
```bash
python -m pytest backend/tests machine_learning/tests -v
```
FastAPI automatically reloads the updated artifacts on the next request.
