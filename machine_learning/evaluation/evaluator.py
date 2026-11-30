"""
Route Riot - ML Model Evaluation & Residual Diagnostics
Stage 6: Transparent, Non-Fabricated Metrics & Route-Level Breakdown
Chronological evaluation without data leakage.
"""

from pathlib import Path
from typing import Dict, Any, List, Optional, Tuple
import logging
import numpy as np
import pandas as pd
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score

from machine_learning.config.settings import ARTIFACTS_DIR

logger = logging.getLogger(__name__)


class ModelEvaluator:
    """
    Evaluates regression models for transit demand forecasting.
    Computes MAE, RMSE, R-squared, residuals, and route-level error distributions.
    """

    @staticmethod
    def calculate_metrics(y_true: np.ndarray, y_pred: np.ndarray) -> Dict[str, float]:
        """
        Computes canonical regression metrics without falsifying performance.
        """
        y_t = np.asarray(y_true, dtype=float)
        y_p = np.asarray(y_pred, dtype=float)

        mae = float(mean_absolute_error(y_t, y_p))
        mse = float(mean_squared_error(y_t, y_p))
        rmse = float(np.sqrt(mse))

        # Safe R-squared calculation
        total_variance = np.var(y_t)
        if total_variance > 1e-9:
            r2 = float(r2_score(y_t, y_p))
        else:
            r2 = 0.0

        # Safe MAPE calculation (avoiding zero division)
        non_zero_mask = np.abs(y_t) > 1e-5
        if np.any(non_zero_mask):
            mape = float(np.mean(np.abs((y_t[non_zero_mask] - y_p[non_zero_mask]) / y_t[non_zero_mask])) * 100.0)
        else:
            mape = 0.0

        return {
            "mae": round(mae, 3),
            "rmse": round(rmse, 3),
            "r2_score": round(r2, 4),
            "mape_pct": round(mape, 2)
        }

    @staticmethod
    def analyze_residuals(y_true: np.ndarray, y_pred: np.ndarray) -> Dict[str, Any]:
        """
        Performs residual diagnostic analysis: bias, spread, and quantile errors.
        """
        y_t = np.asarray(y_true, dtype=float)
        y_p = np.asarray(y_pred, dtype=float)
        residuals = y_t - y_p

        return {
            "mean_residual_bias": round(float(np.mean(residuals)), 3),
            "residual_std": round(float(np.std(residuals)), 3),
            "median_absolute_error": round(float(np.median(np.abs(residuals))), 3),
            "max_underestimate": round(float(np.max(residuals)), 3),  # Actual > Pred
            "max_overestimate": round(float(np.min(residuals)), 3),   # Actual < Pred
            "residuals_quantile_25": round(float(np.percentile(residuals, 25)), 3),
            "residuals_quantile_75": round(float(np.percentile(residuals, 75)), 3),
        }

    def evaluate_by_route(
        self,
        y_true: np.ndarray,
        y_pred: np.ndarray,
        routes: pd.Series,
        min_samples: int = 10
    ) -> Dict[str, Any]:
        """
        Computes route-specific performance breakdown for corridors meeting sample threshold.
        """
        eval_df = pd.DataFrame({
            "route": routes.values,
            "y_true": np.asarray(y_true),
            "y_pred": np.asarray(y_pred)
        })

        route_breakdown = {}
        grouped = eval_df.groupby("route")

        for route_id, group in grouped:
            if len(group) >= min_samples:
                rt_true = group["y_true"].values
                rt_pred = group["y_pred"].values
                route_breakdown[str(route_id)] = {
                    "sample_count": len(group),
                    "mae": round(float(mean_absolute_error(rt_true, rt_pred)), 2),
                    "rmse": round(float(np.sqrt(mean_squared_error(rt_true, rt_pred))), 2),
                    "mean_actual_demand": round(float(np.mean(rt_true)), 1),
                    "mean_predicted_demand": round(float(np.mean(rt_pred)), 1)
                }

        return route_breakdown

    def generate_evaluation_plots(
        self,
        y_true: np.ndarray,
        y_pred: np.ndarray,
        output_dir: Optional[Path] = None,
        prefix: str = "model"
    ) -> List[Path]:
        """
        Generates and saves Actual vs Predicted and Residual plots.
        """
        saved_plots = []
        target_dir = output_dir or ARTIFACTS_DIR
        target_dir.mkdir(parents=True, exist_ok=True)

        try:
            import matplotlib
            matplotlib.use("Agg")  # Non-interactive backend
            import matplotlib.pyplot as plt

            # 1. Actual vs Predicted Plot (take latest 150 points for legible time-series view)
            fig, ax = plt.subplots(figsize=(12, 5))
            plot_samples = min(150, len(y_true))
            x_axis = range(plot_samples)
            ax.plot(x_axis, y_true[-plot_samples:], label="Actual Demand", color="#1E88E5", linewidth=2.0)
            ax.plot(x_axis, y_pred[-plot_samples:], label="Predicted Demand", color="#E53935", linestyle="--", linewidth=2.0)
            ax.set_title(f"Route Riot Transit Demand: Actual vs Predicted (Chronological Holdout)")
            ax.set_xlabel("Chronological Time Steps (Holdout Index)")
            ax.set_ylabel("Passenger Demand")
            ax.legend(loc="upper right")
            ax.grid(True, linestyle=":", alpha=0.6)
            plt.tight_layout()

            actual_vs_pred_file = target_dir / f"{prefix}_actual_vs_predicted.png"
            plt.savefig(actual_vs_pred_file, dpi=150)
            plt.close(fig)
            saved_plots.append(actual_vs_pred_file)

            # 2. Residual Distribution Plot
            fig, ax = plt.subplots(figsize=(8, 4))
            residuals = y_true - y_pred
            ax.hist(residuals, bins=35, color="#5E35B1", edgecolor="black", alpha=0.75)
            ax.axvline(0, color="red", linestyle="--", linewidth=1.5, label="Zero Bias Line")
            ax.set_title("Demand Forecast Residual Distribution (Actual - Predicted)")
            ax.set_xlabel("Residual Error")
            ax.set_ylabel("Frequency")
            ax.legend()
            ax.grid(True, linestyle=":", alpha=0.6)
            plt.tight_layout()

            residual_file = target_dir / f"{prefix}_residual_distribution.png"
            plt.savefig(residual_file, dpi=150)
            plt.close(fig)
            saved_plots.append(residual_file)

        except Exception as e:
            logger.warning(f"Could not generate matplotlib evaluation plots: {e}")

        return saved_plots
