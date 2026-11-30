"""
Route Riot - ML Model Training & Chronological Selection Pipeline
Stage 5: Baseline vs. Random Forest vs. XGBoost Modeling
Stage 7: Model & Pipeline Artifact Persistence
"""

from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Any, List, Optional, Tuple
import json
import logging
import joblib
import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.dummy import DummyRegressor

from machine_learning.config.settings import (
    ARTIFACTS_DIR,
    RANDOM_SEED,
    TRAIN_RATIO,
    VAL_RATIO,
    TEST_RATIO
)
from machine_learning.preprocessing.feature_engineer import FeatureEngineer
from machine_learning.evaluation.evaluator import ModelEvaluator

logger = logging.getLogger(__name__)
if not logger.handlers:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")


class ModelTrainingPipeline:
    """
    Coordinates chronological dataset splitting, baseline benchmarking,
    ensemble modeling, model evaluation, and artifact serialization.
    """

    def __init__(self, artifacts_dir: Optional[Path] = None):
        self.artifacts_dir = artifacts_dir or ARTIFACTS_DIR
        self.artifacts_dir.mkdir(parents=True, exist_ok=True)
        self.evaluator = ModelEvaluator()
        self.feature_engineer = FeatureEngineer()

    def chronological_split(
        self,
        X: pd.DataFrame,
        y: pd.Series
    ) -> Tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.Series, pd.Series, pd.Series]:
        """
        Splits features and target chronologically without random shuffling to prevent future leakage.
        """
        n = len(X)
        train_end = int(n * TRAIN_RATIO)
        val_end = int(n * (TRAIN_RATIO + VAL_RATIO))

        X_train, y_train = X.iloc[:train_end], y.iloc[:train_end]
        X_val, y_val = X.iloc[train_end:val_end], y.iloc[train_end:val_end]
        X_test, y_test = X.iloc[val_end:], y.iloc[val_end:]

        logger.info(
            f"Chronological split sizes: Train={len(X_train)} (70%), "
            f"Val={len(X_val)} (15%), Test={len(X_test)} (15%)"
        )
        return X_train, X_val, X_test, y_train, y_val, y_test

    def train_and_evaluate(
        self,
        clean_df: pd.DataFrame,
        target_col: str,
        date_col: Optional[str] = None,
        route_col: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Executes end-to-end model training, comparing Baseline, Random Forest, and XGBoost.
        """
        logger.info(f"Extracting verified features for target: '{target_col}'...")
        X, y, feature_meta = self.feature_engineer.build_features(
            df=clean_df,
            target_col=target_col,
            date_col=date_col,
            route_col=route_col,
            fit_encoders=True
        )

        X_train, X_val, X_test, y_train, y_val, y_test = self.chronological_split(X, y)

        models = {}
        eval_results = {}

        # 1. Baseline Model (Dummy Mean Regressor)
        logger.info("Training Baseline Model (Mean Regressor)...")
        baseline = DummyRegressor(strategy="mean")
        baseline.fit(X_train, y_train)
        models["baseline"] = baseline
        val_pred_base = baseline.predict(X_val)
        eval_results["baseline"] = {
            "validation": self.evaluator.calculate_metrics(y_val.values, val_pred_base),
            "model_type": "DummyRegressor(strategy='mean')"
        }

        # 2. Random Forest Regressor
        logger.info("Training Random Forest Regressor...")
        rf = RandomForestRegressor(
            n_estimators=100,
            max_depth=12,
            min_samples_split=4,
            random_state=RANDOM_SEED,
            n_jobs=-1
        )
        rf.fit(X_train, y_train)
        models["random_forest"] = rf
        val_pred_rf = rf.predict(X_val)
        eval_results["random_forest"] = {
            "validation": self.evaluator.calculate_metrics(y_val.values, val_pred_rf),
            "model_type": "RandomForestRegressor(n_estimators=100, max_depth=12)"
        }

        # 3. XGBoost Regressor (if available)
        try:
            from xgboost import XGBRegressor
            logger.info("Training XGBoost Regressor...")
            xgb = XGBRegressor(
                n_estimators=150,
                max_depth=6,
                learning_rate=0.08,
                subsample=0.85,
                colsample_bytree=0.85,
                random_state=RANDOM_SEED,
                n_jobs=-1
            )
            xgb.fit(X_train, y_train)
            models["xgboost"] = xgb
            val_pred_xgb = xgb.predict(X_val)
            eval_results["xgboost"] = {
                "validation": self.evaluator.calculate_metrics(y_val.values, val_pred_xgb),
                "model_type": "XGBRegressor(n_estimators=150, max_depth=6, lr=0.08)"
            }
        except ImportError:
            logger.warning("XGBoost not available; proceeding with Random Forest and Baseline.")

        # 4. Model Selection (Selecting model with lowest Validation MAE)
        best_name = min(
            [m for m in models.keys() if m != "baseline"],
            key=lambda k: eval_results[k]["validation"]["mae"],
            default="baseline"
        )
        best_model = models[best_name]
        logger.info(f"Selected Champion Model: '{best_name.upper()}' (Validation MAE: {eval_results[best_name]['validation']['mae']})")

        # 5. Final Holdout Test Evaluation
        test_pred = best_model.predict(X_test)
        test_metrics = self.evaluator.calculate_metrics(y_test.values, test_pred)
        residual_diagnostics = self.evaluator.analyze_residuals(y_test.values, test_pred)

        # Route-level breakdown on test set (if route column present)
        route_performance = {}
        if route_col and route_col in clean_df.columns:
            test_routes = clean_df.iloc[len(X_train) + len(X_val):][route_col]
            route_performance = self.evaluator.evaluate_by_route(y_test.values, test_pred, test_routes)

        # Generate evaluation plots
        saved_plots = self.evaluator.generate_evaluation_plots(
            y_true=y_test.values,
            y_pred=test_pred,
            output_dir=self.artifacts_dir,
            prefix=best_name
        )

        # 6. Artifact Persistence (Stage 7)
        training_timestamp = datetime.now(timezone.utc).isoformat()
        artifacts_saved = self._save_artifacts(
            best_model=best_model,
            best_name=best_name,
            feature_meta=feature_meta,
            eval_results=eval_results,
            test_metrics=test_metrics,
            residual_diagnostics=residual_diagnostics,
            route_performance=route_performance,
            training_timestamp=training_timestamp
        )

        pipeline_summary = {
            "status": "success",
            "champion_model": best_name,
            "training_date": training_timestamp,
            "feature_count": feature_meta["num_features"],
            "features_used": feature_meta["feature_columns"],
            "model_comparison": eval_results,
            "test_holdout_metrics": test_metrics,
            "residual_diagnostics": residual_diagnostics,
            "route_performance_sample": dict(list(route_performance.items())[:5]),
            "artifacts_persisted": artifacts_saved,
            "plots_generated": [str(p) for p in saved_plots]
        }

        return pipeline_summary

    def _save_artifacts(
        self,
        best_model: Any,
        best_name: str,
        feature_meta: Dict[str, Any],
        eval_results: Dict[str, Any],
        test_metrics: Dict[str, Any],
        residual_diagnostics: Dict[str, Any],
        route_performance: Dict[str, Any],
        training_timestamp: str
    ) -> Dict[str, str]:
        """
        Serializes model, preprocessor, input schema, and metrics with strict version tracking.
        """
        saved = {}

        # 1. Champion Model
        model_file = self.artifacts_dir / "bmtc_demand_model.joblib"
        joblib.dump(best_model, model_file)
        saved["model_path"] = str(model_file)

        # 2. Preprocessing & Feature Engineering Pipeline
        preprocessor_file = self.artifacts_dir / "preprocessor.joblib"
        joblib.dump(self.feature_engineer, preprocessor_file)
        saved["preprocessor_path"] = str(preprocessor_file)

        # 3. Feature Configuration
        feature_config_file = self.artifacts_dir / "feature_config.json"
        with open(feature_config_file, "w", encoding="utf-8") as f:
            json.dump({
                "feature_columns": feature_meta["feature_columns"],
                "target_column": feature_meta["target_column"],
                "route_encoder_classes": list(self.feature_engineer.route_encoder.keys())
            }, f, indent=2)
        saved["feature_config"] = str(feature_config_file)

        # 4. Input Schema
        input_schema_file = self.artifacts_dir / "input_schema.json"
        with open(input_schema_file, "w", encoding="utf-8") as f:
            json.dump({
                "required_fields": ["route_id"],
                "optional_fields": ["timestamp", "hour", "day_of_week", "current_occupancy"],
                "target_variable": feature_meta["target_column"],
                "data_types": {
                    "route_id": "string",
                    "timestamp": "ISO-8601 string",
                    "hour": "integer (0-23)",
                    "day_of_week": "integer (0-6)"
                }
            }, f, indent=2)
        saved["input_schema"] = str(input_schema_file)

        # 5. Model Metadata & Evaluation Results
        metadata_file = self.artifacts_dir / "model_metadata.json"
        with open(metadata_file, "w", encoding="utf-8") as f:
            json.dump({
                "model_name": f"RouteRiot-BMTC-{best_name.upper()}-v1.1",
                "model_type": str(type(best_model).__name__),
                "trained_at": training_timestamp,
                "features": feature_meta["feature_columns"],
                "training_samples": feature_meta["total_samples"],
                "test_metrics": test_metrics,
                "residuals": residual_diagnostics,
                "validation_comparison": eval_results,
                "route_performance": route_performance
            }, f, indent=2)
        saved["metadata_path"] = str(metadata_file)

        logger.info(f"All model artifacts successfully serialized to: {self.artifacts_dir}")
        return saved
