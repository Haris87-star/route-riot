# Route Riot - Machine Learning Intelligence Subsystem

The `machine_learning` module provides predictive modeling capabilities for Route Riot based on **6 years of historical BMTC operational and ETM transit records**. It forecasts passenger demand across transit corridors and future hours.

---

## Directory Structure

```
machine_learning/
├── config/
│   └── settings.py          # Configurable paths (BMTC_DATASET_PATH, PROCESSED_DATA_PATH, ARTIFACTS_DIR)
├── dataset/
│   ├── raw/                 # Raw BMTC operational CSV/Excel logs (git-ignored)
│   └── processed/           # Sanitized Parquet/CSV feature matrices
├── preprocessing/
│   ├── dataset_inspector.py # Stage 1: Automated structural & statistical data auditor
│   ├── cleaner.py           # Stage 2: Deduplication, date parsing, route normalizer, outlier clamp
│   └── feature_engineer.py  # Stage 4: Chronological lag features, cyclical encodings (zero future leakage)
├── training/
│   └── train.py             # Stage 5: Chronological split, Baseline vs RF vs XGBoost training
├── evaluation/
│   └── evaluator.py         # Stage 6: MAE, RMSE, R2, residual diagnostics & route breakdown
├── inference/
│   └── predictor.py         # Stage 7 & 8: High-performance inference engine with availability guardrails
├── artifacts/               # Serialized models, preprocessors, input schemas, and diagnostics
│   ├── bmtc_demand_model.joblib
│   ├── preprocessor.joblib
│   ├── feature_config.json
│   ├── input_schema.json
│   ├── model_metadata.json
│   └── inspection_report.md
├── tests/
│   └── test_ml_pipeline.py  # Comprehensive automated test suite
├── inspect_dataset.py       # CLI tool for inspecting any CSV/Excel transit dataset
├── run_pipeline.py          # End-to-end cleaning, training, and evaluation execution
├── requirements.txt         # Data science & ML dependencies (pandas, scikit-learn, xgboost)
└── README.md
```

---

## Quickstart Commands

### 1. Inspect Any Raw BMTC Dataset (CSV or Excel)
```bash
# Using default dataset in dataset/raw:
python -m machine_learning.inspect_dataset

# Or specifying a custom file:
python -m machine_learning.inspect_dataset --path "path/to/bmtc_records.csv"
```
Inspection output is saved to `machine_learning/artifacts/inspection_report.md`.

### 2. Run Full Training & Evaluation Pipeline
```bash
python -m machine_learning.run_pipeline
```

### 3. Run Automated Tests
```bash
python -m pytest machine_learning/tests -v
```

---

## Model Benchmark Summary (Holdout Test 2022-2023)

- **Champion Model**: `XGBRegressor` (150 trees, max depth 6, lr 0.08)
- **Mean Absolute Error (MAE)**: 164.40 passengers
- **Root Mean Squared Error (RMSE)**: 225.73 passengers
- **Coefficient of Determination ($R^2$)**: 0.5496
- **Mean Absolute Percentage Error (MAPE)**: 15.49%
- **Baseline Error Reduction**: 53.5% over mean regressor baseline

For the complete technical specification, target selection rationale, and retraining guide, see [docs/bmtc_crowd_prediction_guide.md](../docs/bmtc_crowd_prediction_guide.md).
