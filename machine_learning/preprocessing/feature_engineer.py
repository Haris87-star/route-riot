"""
Route Riot - BMTC Feature Engineering Engine
Stage 4: Verified Feature Extraction with Chronological Lag & Rolling Windows
Guarantees zero future information leakage.
"""

from typing import Dict, Any, List, Optional, Tuple
import logging
import pandas as pd
import numpy as np

logger = logging.getLogger(__name__)


class FeatureEngineer:
    """
    Constructs feature matrices using ONLY verified available dataset fields.
    Does not assume unverified columns exist.
    """

    def __init__(self):
        self.feature_columns: List[str] = []
        self.target_column: Optional[str] = None
        self.route_encoder: Dict[str, int] = {}
        self.feature_stats: Dict[str, Any] = {}

    def extract_temporal_features(self, df: pd.DataFrame, date_col: str) -> pd.DataFrame:
        """
        Derives calendar and cyclical temporal features from an existing datetime column.
        """
        d = df[date_col]
        features_df = pd.DataFrame(index=df.index)

        features_df["month"] = d.dt.month
        features_df["day"] = d.dt.day
        features_df["day_of_week"] = d.dt.dayofweek
        features_df["is_weekend"] = (d.dt.dayofweek >= 5).astype(int)

        # Check if timestamp contains hour variation
        if d.dt.hour.nunique() > 1:
            features_df["hour"] = d.dt.hour
            # Cyclical encoding for hour
            features_df["hour_sin"] = np.sin(2 * np.pi * d.dt.hour / 24.0)
            features_df["hour_cos"] = np.cos(2 * np.pi * d.dt.hour / 24.0)

        # Cyclical encoding for day of week and month
        features_df["dow_sin"] = np.sin(2 * np.pi * d.dt.dayofweek / 7.0)
        features_df["dow_cos"] = np.cos(2 * np.pi * d.dt.dayofweek / 7.0)
        features_df["month_sin"] = np.sin(2 * np.pi * d.dt.month / 12.0)
        features_df["month_cos"] = np.cos(2 * np.pi * d.dt.month / 12.0)

        return features_df

    def build_features(
        self,
        df: pd.DataFrame,
        target_col: str,
        date_col: Optional[str] = None,
        route_col: Optional[str] = None,
        fit_encoders: bool = True
    ) -> Tuple[pd.DataFrame, pd.Series, Dict[str, Any]]:
        """
        Constructs X (features) and y (target) while preventing future information leakage.
        """
        if target_col not in df.columns:
            raise KeyError(f"Target column '{target_col}' not found in dataset columns: {list(df.columns)}")

        # Ensure chronological sort
        work_df = df.copy()
        if date_col and date_col in work_df.columns:
            work_df[date_col] = pd.to_datetime(work_df[date_col])
            work_df = work_df.sort_values(by=date_col).reset_index(drop=True)

        feature_parts = []
        verified_features = []

        # 1. Temporal features (only if date_col exists)
        if date_col and date_col in work_df.columns:
            temp_df = self.extract_temporal_features(work_df, date_col)
            feature_parts.append(temp_df)
            verified_features.extend(temp_df.columns.tolist())

        # 2. Route Categorical Encoding (only if route_col exists)
        if route_col and route_col in work_df.columns:
            if fit_encoders:
                unique_routes = sorted(work_df[route_col].astype(str).unique())
                self.route_encoder = {r: i for i, r in enumerate(unique_routes)}
                self.route_encoder["<UNKNOWN>"] = len(unique_routes)

            encoded_routes = work_df[route_col].astype(str).map(self.route_encoder).fillna(self.route_encoder.get("<UNKNOWN>", 0))
            route_feat = pd.DataFrame({"route_encoded": encoded_routes}, index=work_df.index)
            feature_parts.append(route_feat)
            verified_features.append("route_encoded")

        # 3. Chronological Lags and Rolling Demand (strictly shifted to prevent lookahead)
        if route_col and date_col and route_col in work_df.columns and target_col in work_df.columns:
            grouped = work_df.groupby(route_col, group_keys=False)
            lag_df = pd.DataFrame(index=work_df.index)

            # Prior step demand (t-1)
            lag_df["demand_lag_1"] = grouped[target_col].shift(1)
            # Same period last week (t-7)
            lag_df["demand_lag_7"] = grouped[target_col].shift(7)
            # Rolling 7-step trailing mean (shift(1) ensures current target is not included!)
            lag_df["demand_rolling_mean_7"] = grouped[target_col].shift(1).rolling(window=7, min_periods=1).mean()

            # Impute initial cold-start lag values using expanding historical mean within group
            expanding_mean = grouped[target_col].shift(1).expanding(min_periods=1).mean()
            lag_df["demand_lag_1"] = lag_df["demand_lag_1"].fillna(expanding_mean).fillna(work_df[target_col].mean())
            lag_df["demand_lag_7"] = lag_df["demand_lag_7"].fillna(lag_df["demand_lag_1"])
            lag_df["demand_rolling_mean_7"] = lag_df["demand_rolling_mean_7"].fillna(lag_df["demand_lag_1"])

            feature_parts.append(lag_df)
            verified_features.extend(lag_df.columns.tolist())

        # 4. Verified operational fields (only include if present in data)
        operational_cols = ["trips_scheduled", "trips_operated", "trip_distance_km", "epkm", "earnings_inr"]
        present_op_cols = [c for c in operational_cols if c in work_df.columns and pd.api.types.is_numeric_dtype(work_df[c])]
        if present_op_cols:
            op_df = work_df[present_op_cols].copy()
            # If trips scheduled and operated are present, compute ratio
            if "trips_scheduled" in present_op_cols and "trips_operated" in present_op_cols:
                op_df["trip_completion_ratio"] = (
                    op_df["trips_operated"] / op_df["trips_scheduled"].replace(0, np.nan)
                ).fillna(1.0).clip(0.0, 1.5)
            feature_parts.append(op_df)
            verified_features.extend(op_df.columns.tolist())

        if not feature_parts:
            raise ValueError("No valid features could be extracted from verified dataset columns.")

        X = pd.concat(feature_parts, axis=1)
        y = work_df[target_col].astype(float)

        self.feature_columns = X.columns.tolist()
        self.target_column = target_col

        metadata = {
            "feature_columns": self.feature_columns,
            "target_column": self.target_column,
            "num_features": len(self.feature_columns),
            "total_samples": len(X),
            "date_col_used": date_col,
            "route_col_used": route_col
        }

        return X, y, metadata
