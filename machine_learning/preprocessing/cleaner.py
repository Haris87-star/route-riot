"""
Route Riot - BMTC Data Cleaner
Stage 2: Rigorous Data Cleaning & Normalization Engine
Preserves raw source datasets while generating sanitized, validated features.
"""

from pathlib import Path
from typing import Dict, Any, List, Optional, Tuple, Union
import logging
import re
import pandas as pd
import numpy as np

from machine_learning.config.settings import DEFAULT_PROCESSED_DIR

logger = logging.getLogger(__name__)
if not logger.handlers:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")


class DataCleaningReport:
    """Audit log capturing every modification, drop, and imputation during cleaning."""

    def __init__(self):
        self.initial_rows: int = 0
        self.final_rows: int = 0
        self.duplicates_removed: int = 0
        self.missing_dropped: int = 0
        self.missing_imputed: Dict[str, int] = {}
        self.negative_values_fixed: Dict[str, int] = {}
        self.outliers_detected: Dict[str, int] = {}
        self.outlier_bounds: Dict[str, Tuple[float, float]] = {}
        self.normalized_routes_count: int = 0

    def to_dict(self) -> Dict[str, Any]:
        return {
            "initial_rows": self.initial_rows,
            "final_rows": self.final_rows,
            "retention_rate_pct": round((self.final_rows / self.initial_rows * 100.0), 2) if self.initial_rows > 0 else 0.0,
            "duplicates_removed": self.duplicates_removed,
            "missing_dropped": self.missing_dropped,
            "missing_imputed": self.missing_imputed,
            "negative_values_fixed": self.negative_values_fixed,
            "outliers_detected": self.outliers_detected,
            "outlier_bounds": self.outlier_bounds,
            "normalized_routes_count": self.normalized_routes_count
        }


class DataCleaner:
    """
    Cleans raw BMTC transit data without corrupting raw files.
    """

    @staticmethod
    def normalize_route_id(val: Any) -> str:
        """
        Normalizes Bangalore BMTC route strings into canonical formats:
        e.g. '335-E', '335 e', ' 335E ' -> '335E'
             'KIA - 8', 'kia-8' -> 'KIA-8'
             'g-4', 'G 4' -> 'G-4'
        """
        if pd.isna(val):
            return "UNKNOWN"
        s = str(val).strip().upper()
        # Remove inner whitespace around hyphens: 'KIA - 8' -> 'KIA-8'
        s = re.sub(r"\s*-\s*", "-", s)
        # Remove whitespace between alphanumeric: '335 E' -> '335E', but preserve special 'V-335E'
        if not re.search(r"^[A-Z]+-\d+", s):
            s = re.sub(r"\s+", "", s)
        return s

    def clean(
        self,
        df: pd.DataFrame,
        date_column: Optional[str] = None,
        route_column: Optional[str] = None,
        demand_column: Optional[str] = None,
        save_processed: bool = True,
        output_filename: str = "bmtc_cleaned.parquet"
    ) -> Tuple[pd.DataFrame, Dict[str, Any]]:
        """
        Executes end-to-end cleaning and returns (cleaned_df, cleaning_audit_dict).
        Never modifies the incoming raw DataFrame in-place.
        """
        clean_df = df.copy()
        report = DataCleaningReport()
        report.initial_rows = len(clean_df)

        if report.initial_rows == 0:
            return clean_df, report.to_dict()

        # 1. Deduplication where justified
        # Exact duplicate rows represent duplicate sensor/ETM polling events
        dup_mask = clean_df.duplicated()
        report.duplicates_removed = int(dup_mask.sum())
        if report.duplicates_removed > 0:
            clean_df = clean_df.drop_duplicates().reset_index(drop=True)
            logger.info(f"Removed {report.duplicates_removed} exact duplicate records.")

        # 2. Identify critical columns if not explicitly provided
        if not date_column:
            for col in clean_df.columns:
                if any(k in str(col).lower() for k in ("date", "timestamp", "datetime", "trip_date")):
                    date_column = col
                    break

        if not route_column:
            for col in clean_df.columns:
                if any(k in str(col).lower() for k in ("route_no", "route_id", "route", "line")):
                    route_column = col
                    break

        if not demand_column:
            for col in clean_df.columns:
                if any(k in str(col).lower() for k in ("passenger", "passengers", "pax", "count", "headcount", "occupancy")):
                    demand_column = col
                    break

        # 3. Route ID normalization
        if route_column and route_column in clean_df.columns:
            clean_df[route_column] = clean_df[route_column].apply(self.normalize_route_id)
            # Drop invalid or UNKNOWN route placeholders
            invalid_route_mask = clean_df[route_column].isin(["UNKNOWN", "", "NONE", "NULL"])
            dropped_routes = int(invalid_route_mask.sum())
            if dropped_routes > 0:
                clean_df = clean_df[~invalid_route_mask].reset_index(drop=True)
                report.missing_dropped += dropped_routes
            report.normalized_routes_count = int(clean_df[route_column].nunique())

        # 4. Date parsing & temporal ordering
        if date_column and date_column in clean_df.columns:
            clean_df[date_column] = pd.to_datetime(clean_df[date_column], errors="coerce")
            invalid_dates = clean_df[date_column].isnull()
            dropped_dates = int(invalid_dates.sum())
            if dropped_dates > 0:
                clean_df = clean_df[~invalid_dates].reset_index(drop=True)
                report.missing_dropped += dropped_dates
                logger.info(f"Dropped {dropped_dates} rows with unparseable date values.")

            # Chronological sort (prevent future data leakage)
            clean_df = clean_df.sort_values(by=date_column).reset_index(drop=True)

        # 5. Numerical validation (non-negativity for passengers and physical dimensions)
        numeric_cols = clean_df.select_dtypes(include=[np.number]).columns
        for col in numeric_cols:
            neg_mask = clean_df[col] < 0
            neg_count = int(neg_mask.sum())
            if neg_count > 0:
                # Negative passenger counts are sensor errors; clamp to 0
                clean_df.loc[neg_mask, col] = 0
                report.negative_values_fixed[col] = neg_count

        # 6. Demand column outlier investigation
        if demand_column and demand_column in clean_df.columns and pd.api.types.is_numeric_dtype(clean_df[demand_column]):
            demand_series = clean_df[demand_column].dropna()
            if not demand_series.empty and len(demand_series) > 20:
                q25 = demand_series.quantile(0.25)
                q75 = demand_series.quantile(0.75)
                iqr = q75 - q25
                upper_fence = q75 + 4.0 * iqr  # 4.0 IQR accommodates genuine extreme festival spikes
                lower_fence = max(0.0, q25 - 4.0 * iqr)

                report.outlier_bounds[demand_column] = (round(float(lower_fence), 2), round(float(upper_fence), 2))

                outlier_mask = (clean_df[demand_column] > upper_fence) | (clean_df[demand_column] < lower_fence)
                outlier_count = int(outlier_mask.sum())
                report.outliers_detected[demand_column] = outlier_count

                if outlier_count > 0:
                    # Winsorize / clamp extreme artifacts rather than blind deletion to maintain time continuum
                    clean_df[demand_column] = clean_df[demand_column].clip(lower=lower_fence, upper=upper_fence)
                    logger.info(f"Winsorized {outlier_count} non-physical outlier values in '{demand_column}'.")

        # 7. Missing value handling in remaining columns
        for col in clean_df.columns:
            null_count = int(clean_df[col].isnull().sum())
            if null_count > 0:
                if pd.api.types.is_numeric_dtype(clean_df[col]):
                    # Forward-fill within time series, then backward fill, then median fallback
                    clean_df[col] = clean_df[col].ffill().bfill().fillna(clean_df[col].median() if not pd.isna(clean_df[col].median()) else 0)
                    report.missing_imputed[col] = null_count
                else:
                    clean_df[col] = clean_df[col].fillna("UNKNOWN")
                    report.missing_imputed[col] = null_count

        report.final_rows = len(clean_df)

        # 8. Save sanitized dataset (preserving raw completely)
        if save_processed:
            output_dir = DEFAULT_PROCESSED_DIR
            output_dir.mkdir(parents=True, exist_ok=True)
            if output_filename.endswith(".parquet"):
                save_target = output_dir / output_filename
                try:
                    clean_df.to_parquet(save_target, index=False)
                    logger.info(f"Saved processed dataset to: {save_target}")
                except Exception:
                    # Fallback to CSV if pyarrow/fastparquet not present
                    save_target = output_dir / output_filename.replace(".parquet", ".csv")
                    clean_df.to_csv(save_target, index=False)
                    logger.info(f"Saved processed dataset to fallback CSV: {save_target}")
            else:
                save_target = output_dir / output_filename
                clean_df.to_csv(save_target, index=False)

        return clean_df, report.to_dict()
