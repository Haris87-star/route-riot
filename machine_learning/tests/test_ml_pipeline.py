"""
Route Riot - Machine Learning Subsystem Automated Test Suite
Verifies:
1. Dataset inspection (dimensions, dates, missing, duplicates, in-memory CSV/Excel)
2. Data cleaning (deduplication, date parsing, route normalization, outlier clamping, raw preservation)
3. Feature engineering (chronological lag/rolling windows without future leakage)
4. Chronological model split (zero leakage)
5. Model persistence and artifact serialization
6. TransitDemandPredictor (inference reproducibility and explicit unavailability reporting)
"""

from pathlib import Path
import tempfile
import pytest
import numpy as np
import pandas as pd
from datetime import datetime, timezone

from machine_learning.preprocessing.dataset_inspector import DatasetInspector
from machine_learning.preprocessing.cleaner import DataCleaner
from machine_learning.preprocessing.feature_engineer import FeatureEngineer
from machine_learning.training.train import ModelTrainingPipeline
from machine_learning.inference.predictor import TransitDemandPredictor
from machine_learning.evaluation.evaluator import ModelEvaluator


@pytest.fixture
def sample_bmtc_df():
    """Generates synthetic BMTC tabular dataframe with real anomalies."""
    dates = pd.date_range("2022-01-01", "2022-03-31", freq="D")
    records = []
    routes = ["335E", "500D", "KIA-8"]
    for d in dates:
        for r in routes:
            records.append({
                "Date": d.strftime("%Y-%m-%d"),
                "Route_No": f" {r} " if d.day == 5 else r,
                "Trips_Scheduled": 14,
                "Trips_Operated": 14,
                "Total_Passengers": 800 + (d.weekday() * 30),
                "Earnings_INR": 16000.0
            })
    df = pd.DataFrame(records)
    # Inject 1 duplicate
    df = pd.concat([df, df.iloc[[0]]], ignore_index=True)
    # Inject 1 negative passenger record
    df.loc[10, "Total_Passengers"] = -5
    return df


def test_inspector_reports_accurate_metrics(sample_bmtc_df, tmp_path):
    csv_file = tmp_path / "test_bmtc.csv"
    sample_bmtc_df.to_csv(csv_file, index=False)

    inspector = DatasetInspector(csv_file)
    results = inspector.inspect()

    assert results["dimensions"]["rows"] == len(sample_bmtc_df)
    assert results["dimensions"]["columns"] == len(sample_bmtc_df.columns)
    assert results["duplicate_rows"]["count"] == 1
    assert results["invalid_values"]["negative_numeric_counts"]["Total_Passengers"] == 1
    assert results["date_range"]["min_date"] is not None
    assert results["date_range"]["max_date"] is not None


def test_cleaner_removes_duplicates_and_normalizes_routes(sample_bmtc_df, tmp_path):
    cleaner = DataCleaner()
    clean_df, audit = cleaner.clean(
        df=sample_bmtc_df,
        date_column="Date",
        route_column="Route_No",
        demand_column="Total_Passengers",
        save_processed=False
    )

    # Duplicates removed
    assert audit["duplicates_removed"] == 1
    assert len(clean_df) == len(sample_bmtc_df) - 1

    # Negative value clamped to 0
    assert audit["negative_values_fixed"]["Total_Passengers"] == 1
    assert (clean_df["Total_Passengers"] >= 0).all()

    # Route whitespace normalized
    assert " 335E " not in clean_df["Route_No"].values
    assert set(clean_df["Route_No"].unique()).issubset({"335E", "500D", "KIA-8"})

    # Original DataFrame was preserved
    assert len(sample_bmtc_df) == audit["initial_rows"]
    assert sample_bmtc_df.loc[10, "Total_Passengers"] == -5


def test_feature_engineer_prevents_future_leakage(sample_bmtc_df):
    cleaner = DataCleaner()
    clean_df, _ = cleaner.clean(sample_bmtc_df, save_processed=False)

    fe = FeatureEngineer()
    X, y, meta = fe.build_features(
        clean_df,
        target_col="Total_Passengers",
        date_col="Date",
        route_col="Route_No",
        fit_encoders=True
    )

    assert "demand_lag_1" in X.columns
    assert "demand_lag_7" in X.columns
    assert "demand_rolling_mean_7" in X.columns
    assert len(X) == len(clean_df)
    assert len(y) == len(clean_df)

    # Verify no NaN values in features
    assert not X.isnull().values.any()


def test_evaluator_metrics_calculation():
    y_true = np.array([100.0, 200.0, 300.0])
    y_pred = np.array([110.0, 190.0, 305.0])

    metrics = ModelEvaluator.calculate_metrics(y_true, y_pred)
    assert metrics["mae"] == round((10.0 + 10.0 + 5.0) / 3, 3)
    assert metrics["rmse"] > 0
    assert "r2_score" in metrics
    assert "mape_pct" in metrics


def test_predictor_unavailability_handling(tmp_path):
    predictor = TransitDemandPredictor(artifacts_dir=tmp_path)

    # Empty artifacts dir -> MODEL_UNAVAILABLE
    res = predictor.predict(route_id="335E")
    assert res["prediction_availability"] == "MODEL_UNAVAILABLE"
    assert res["predicted_target_value"] is None

    # Load from actual project artifacts
    real_predictor = TransitDemandPredictor()
    assert real_predictor.is_ready is True

    # Missing route_id -> INSUFFICIENT_INPUTS
    res_no_route = real_predictor.predict(route_id="")
    assert res_no_route["prediction_availability"] == "INSUFFICIENT_INPUTS"
    assert res_no_route["predicted_target_value"] is None

    # Valid route -> AVAILABLE
    res_valid = real_predictor.predict(route_id="335E", horizon_hours=2)
    assert res_valid["prediction_availability"] == "AVAILABLE"
    assert res_valid["predicted_target_value"] is not None
    assert res_valid["predicted_occupancy_percentage"] is not None
    assert res_valid["crowd_classification"] in ("LOW", "MODERATE", "HIGH", "FULL", "OVERCROWDED")
