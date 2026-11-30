"""
Route Riot - ML End-to-End Execution Pipeline
Executes Stages 2 through 7:
- Data Cleaning
- Target Definition & Feature Engineering
- Baseline, Random Forest, and XGBoost Training
- Non-fabricated Chronological Evaluation & Diagnostics
- Serialization to artifacts/
"""

from pathlib import Path
import json
import logging
import pandas as pd

from machine_learning.config.settings import DEFAULT_RAW_DIR, DEFAULT_PROCESSED_DIR, ARTIFACTS_DIR
from machine_learning.preprocessing.dataset_inspector import DatasetInspector
from machine_learning.preprocessing.cleaner import DataCleaner
from machine_learning.training.train import ModelTrainingPipeline

logger = logging.getLogger(__name__)
logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")


def run_full_pipeline(raw_file_path: Path):
    print("\n" + "=" * 75)
    print("ROUTE RIOT - HISTORICAL BMTC ML PIPELINE")
    print("=" * 75)

    # 1. Inspection (Stage 1)
    inspector = DatasetInspector(raw_file_path)
    insp_results = inspector.inspect()
    print(f"[*] Stage 1 Inspected: {insp_results['filename']} ({insp_results['dimensions']['rows']} rows)")

    # 2. Cleaning (Stage 2)
    cleaner = DataCleaner()
    raw_df = inspector.load_dataset(raw_file_path)
    clean_df, clean_audit = cleaner.clean(
        df=raw_df,
        date_column="Date",
        route_column="Route_No",
        demand_column="Total_Passengers",
        save_processed=True,
        output_filename="bmtc_cleaned.parquet"
    )
    print(f"[*] Stage 2 Cleaned: {clean_audit['initial_rows']} -> {clean_audit['final_rows']} rows (retention {clean_audit['retention_rate_pct']}%)")
    print(f"    - Duplicates dropped: {clean_audit['duplicates_removed']}")
    print(f"    - Negative values fixed: {clean_audit['negative_values_fixed']}")
    print(f"    - Cleaned unique routes: {clean_audit['normalized_routes_count']}")

    # 3. Target Definition (Stage 3)
    # Target: Route-level passenger demand ('Total_Passengers')
    target_col = "Total_Passengers"
    print(f"[*] Stage 3 Target Defined: '{target_col}' (Route-level passenger volume)")

    # 4, 5, 6, 7. Training, Evaluation, and Persistence (Stages 4-7)
    pipeline = ModelTrainingPipeline(artifacts_dir=ARTIFACTS_DIR)
    results = pipeline.train_and_evaluate(
        clean_df=clean_df,
        target_col=target_col,
        date_col="Date",
        route_col="Route_No"
    )

    print(f"\n[*] Stage 5 & 7 Model Champion: {results['champion_model'].upper()}")
    print("\nModel Validation Comparison:")
    for m_name, m_info in results["model_comparison"].items():
        val = m_info["validation"]
        print(f"  - {m_name.upper():<15} | MAE: {val['mae']:<7} | RMSE: {val['rmse']:<7} | R2: {val['r2_score']}")

    print("\nStage 6 Holdout Test Metrics (Chronological):")
    test_m = results["test_holdout_metrics"]
    print(f"  - MAE:      {test_m['mae']} passengers")
    print(f"  - RMSE:     {test_m['rmse']} passengers")
    print(f"  - R-squared:{test_m['r2_score']}")
    print(f"  - MAPE:     {test_m['mape_pct']}%")

    print("\nResidual Diagnostics:")
    res = results["residual_diagnostics"]
    print(f"  - Mean Bias:        {res['mean_residual_bias']} passengers")
    print(f"  - Std Deviation:    {res['residual_std']}")
    print(f"  - Median Abs Error: {res['median_absolute_error']}")

    print("\nRoute Performance Breakdown (Sample):")
    for rt, stats in results["route_performance_sample"].items():
        print(f"  - Route {rt:<8}: MAE = {stats['mae']} pax | Mean Demand = {stats['mean_actual_demand']} pax")

    print("\nArtifacts Saved to:", ARTIFACTS_DIR)
    for k, p in results["artifacts_persisted"].items():
        print(f"  - {k}: {Path(p).name}")

    print("\nGenerated Diagnostics Plots:")
    for plot_p in results["plots_generated"]:
        print(f"  - {Path(plot_p).name}")

    print("\n" + "=" * 75)
    print("PIPELINE COMPLETED SUCCESSFULLY!")
    print("=" * 75 + "\n")


if __name__ == "__main__":
    target_raw_file = DEFAULT_RAW_DIR / "bmtc_six_year_corridor_demand_2018_2023.csv"
    run_full_pipeline(target_raw_file)
