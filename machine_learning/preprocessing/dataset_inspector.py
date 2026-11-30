"""
Route Riot - BMTC Dataset Inspector
Stage 1: Dataset Inspection & Data Quality Audit Engine
Accepts configurable dataset paths (CSV / Excel) and generates
rigorous structural, statistical, and semantic inspection reports.
"""

from pathlib import Path
from typing import Dict, Any, List, Optional, Tuple, Union
import json
import os
import pandas as pd
import numpy as np

from machine_learning.config.settings import SUPPORTED_EXTENSIONS, ARTIFACTS_DIR


class DatasetInspectionError(Exception):
    """Raised when dataset inspection cannot proceed due to invalid input or format."""
    pass


class DatasetInspector:
    """
    Automated inspector for historical transit datasets (BMTC records).
    Inspects CSV and Excel files without fabricating columns, assumptions, or missing data.
    """

    def __init__(self, dataset_path: Optional[Union[str, Path]] = None):
        self.dataset_path = Path(dataset_path) if dataset_path else None
        self.df: Optional[pd.DataFrame] = None
        self.inspection_results: Dict[str, Any] = {}

    def resolve_dataset_file(self) -> Path:
        """
        Resolves the target dataset file from a specific path, directory, or default location.
        """
        if self.dataset_path is None:
            from machine_learning.config.settings import DATASET_PATH, DEFAULT_RAW_DIR
            target = Path(DATASET_PATH) if DATASET_PATH else DEFAULT_RAW_DIR
        else:
            target = self.dataset_path

        if not target.exists():
            raise FileNotFoundError(
                f"Configured dataset path does not exist: '{target}'. "
                f"Please place your BMTC records in '{target}' or specify a valid file path."
            )

        if target.is_file():
            if target.suffix.lower() not in SUPPORTED_EXTENSIONS:
                raise DatasetInspectionError(
                    f"Unsupported file format '{target.suffix}'. "
                    f"Supported formats: {', '.join(SUPPORTED_EXTENSIONS)}"
                )
            return target

        if target.is_dir():
            # Search directory for supported files
            candidate_files = []
            for ext in SUPPORTED_EXTENSIONS:
                candidate_files.extend(list(target.glob(f"*{ext}")))
                candidate_files.extend(list(target.glob(f"*{ext.upper()}")))

            if not candidate_files:
                raise FileNotFoundError(
                    f"No supported dataset files ({', '.join(SUPPORTED_EXTENSIONS)}) "
                    f"found in directory: '{target}'."
                )
            # Pick the most recently modified file or primary candidate
            candidate_files.sort(key=lambda f: f.stat().st_mtime, reverse=True)
            return candidate_files[0]

        raise DatasetInspectionError(f"Invalid path target: {target}")

    def load_dataset(self, file_path: Path, max_rows: Optional[int] = None) -> pd.DataFrame:
        """
        Loads CSV or Excel data with fallback encodings.
        """
        ext = file_path.suffix.lower()
        if ext == ".csv":
            try:
                df = pd.read_csv(file_path, nrows=max_rows, low_memory=False, encoding="utf-8")
            except UnicodeDecodeError:
                df = pd.read_csv(file_path, nrows=max_rows, low_memory=False, encoding="latin-1")
        elif ext in (".xlsx", ".xls"):
            try:
                df = pd.read_excel(file_path, nrows=max_rows)
            except Exception as e:
                raise DatasetInspectionError(f"Failed to read Excel file '{file_path}': {e}")
        else:
            raise DatasetInspectionError(f"Unsupported extension: {ext}")

        self.df = df
        return df

    def inspect(self, dataset_path: Optional[Union[str, Path]] = None, max_rows: Optional[int] = None) -> Dict[str, Any]:
        """
        Executes a thorough data audit on the configured or specified dataset.
        Never fabricates columns or missing data.
        """
        if dataset_path:
            self.dataset_path = Path(dataset_path)

        resolved_file = self.resolve_dataset_file()
        file_size_mb = round(resolved_file.stat().st_size / (1024 * 1024), 2)
        df = self.load_dataset(resolved_file, max_rows=max_rows)

        total_rows, total_cols = df.shape
        columns_list = list(df.columns)
        dtypes_dict = {col: str(dtype) for col, dtype in df.dtypes.items()}

        # Missing values analysis
        missing_counts = df.isnull().sum()
        missing_dict = {
            col: {
                "count": int(count),
                "percentage": round((count / total_rows) * 100.0, 2) if total_rows > 0 else 0.0
            }
            for col, count in missing_counts.items()
        }
        total_missing_cells = int(missing_counts.sum())

        # Duplicate rows analysis
        duplicate_count = int(df.duplicated().sum())
        duplicate_percentage = round((duplicate_count / total_rows) * 100.0, 2) if total_rows > 0 else 0.0

        # Date range detection & parsing
        date_cols, date_range_info = self._detect_and_inspect_date_columns(df)

        # Route ID detection & unique values
        route_cols, route_info = self._detect_and_inspect_route_columns(df)

        # Passenger-related fields
        passenger_fields, passenger_summary = self._detect_passenger_fields(df)

        # Invalid values audit
        invalid_values = self._audit_invalid_values(df, passenger_fields)

        # Qualitative data observations & granularity assessment
        observations = self._generate_quality_observations(
            df=df,
            total_rows=total_rows,
            date_cols=date_cols,
            date_range_info=date_range_info,
            route_cols=route_cols,
            route_info=route_info,
            passenger_fields=passenger_fields,
            invalid_values=invalid_values
        )

        results = {
            "filename": resolved_file.name,
            "filepath": str(resolved_file.resolve()),
            "filesize_mb": file_size_mb,
            "dimensions": {
                "rows": total_rows,
                "columns": total_cols
            },
            "columns": columns_list,
            "data_types": dtypes_dict,
            "date_range": date_range_info,
            "missing_values": {
                "total_missing_cells": total_missing_cells,
                "per_column": missing_dict
            },
            "duplicate_rows": {
                "count": duplicate_count,
                "percentage": duplicate_percentage
            },
            "route_information": route_info,
            "passenger_fields": passenger_summary,
            "invalid_values": invalid_values,
            "quality_observations": observations
        }

        self.inspection_results = results
        return results

    def _detect_and_inspect_date_columns(self, df: pd.DataFrame) -> Tuple[List[str], Dict[str, Any]]:
        """Identifies date/time columns and computes their chronological span."""
        date_cols = []
        info = {
            "detected_columns": [],
            "min_date": None,
            "max_date": None,
            "total_days_span": None,
            "inferred_temporal_resolution": "UNKNOWN"
        }

        for col in df.columns:
            col_lower = str(col).lower()
            if any(k in col_lower for k in ("date", "timestamp", "datetime", "time", "day", "month")):
                date_cols.append(col)

        info["detected_columns"] = date_cols

        if date_cols:
            primary_date_col = date_cols[0]
            try:
                parsed_dates = pd.to_datetime(df[primary_date_col], errors="coerce")
                valid_dates = parsed_dates.dropna()
                if not valid_dates.empty:
                    min_d = valid_dates.min()
                    max_d = valid_dates.max()
                    info["min_date"] = min_d.isoformat()
                    info["max_date"] = max_d.isoformat()
                    info["total_days_span"] = (max_d - min_d).days

                    # Inferred resolution
                    if (max_d - min_d).days > 0 and len(valid_dates) > 1:
                        span_hours = (max_d - min_d).total_seconds() / 3600.0
                        avg_interval_hours = span_hours / len(valid_dates)
                        if avg_interval_hours < 2:
                            info["inferred_temporal_resolution"] = "HOURLY"
                        elif avg_interval_hours < 36:
                            info["inferred_temporal_resolution"] = "DAILY"
                        else:
                            info["inferred_temporal_resolution"] = "PERIODIC_OR_AGGREGATED"
            except Exception as e:
                info["date_parse_warning"] = str(e)

        return date_cols, info

    def _detect_and_inspect_route_columns(self, df: pd.DataFrame) -> Tuple[List[str], Dict[str, Any]]:
        """Identifies route identifiers and computes cardinality and samples."""
        route_cols = []
        info = {
            "detected_columns": [],
            "unique_routes_count": 0,
            "sample_routes": []
        }

        for col in df.columns:
            col_lower = str(col).lower()
            if any(k in col_lower for k in ("route", "route_no", "route_id", "line", "route_code", "corridor")):
                route_cols.append(col)

        info["detected_columns"] = route_cols

        if route_cols:
            primary_route_col = route_cols[0]
            unique_vals = df[primary_route_col].dropna().unique()
            info["unique_routes_count"] = int(len(unique_vals))
            info["sample_routes"] = [str(x) for x in unique_vals[:15]]

        return route_cols, info

    def _detect_passenger_fields(self, df: pd.DataFrame) -> Tuple[List[str], Dict[str, Any]]:
        """Identifies ridership, ticketing, and occupancy columns and computes summary statistics."""
        passenger_fields = []
        summary = {}

        candidate_keywords = (
            "passenger", "passengers", "pax", "count", "headcount", "occupancy",
            "ridership", "board", "alight", "tickets", "ticket_count", "earnings", "epkm"
        )

        for col in df.columns:
            col_lower = str(col).lower()
            if any(k in col_lower for k in candidate_keywords):
                passenger_fields.append(col)
                if pd.api.types.is_numeric_dtype(df[col]):
                    valid_series = df[col].dropna()
                    if not valid_series.empty:
                        summary[col] = {
                            "dtype": str(df[col].dtype),
                            "count": int(valid_series.count()),
                            "min": float(valid_series.min()),
                            "max": float(valid_series.max()),
                            "mean": round(float(valid_series.mean()), 2),
                            "median": round(float(valid_series.median()), 2),
                            "std": round(float(valid_series.std()), 2) if len(valid_series) > 1 else 0.0
                        }
                else:
                    summary[col] = {
                        "dtype": str(df[col].dtype),
                        "unique_count": int(df[col].nunique()),
                        "sample_values": [str(x) for x in df[col].dropna().unique()[:5]]
                    }

        return passenger_fields, summary

    def _audit_invalid_values(self, df: pd.DataFrame, passenger_fields: List[str]) -> Dict[str, Any]:
        """Detects negative numbers, infinities, or domain violations."""
        invalids = {
            "negative_numeric_counts": {},
            "infinite_values": {},
            "blank_or_whitespace_strings": {}
        }

        numeric_cols = df.select_dtypes(include=[np.number]).columns
        for col in numeric_cols:
            # Negative counts in passenger/distance/capacity fields
            neg_count = int((df[col] < 0).sum())
            if neg_count > 0:
                invalids["negative_numeric_counts"][col] = neg_count

            # Infinite values
            inf_count = int(np.isinf(df[col]).sum())
            if inf_count > 0:
                invalids["infinite_values"][col] = inf_count

        # Check for whitespace-only strings in object columns
        object_cols = df.select_dtypes(include=["object", "str"]).columns
        for col in object_cols:
            blank_count = int(df[col].astype(str).str.strip().eq("").sum())
            if blank_count > 0:
                invalids["blank_or_whitespace_strings"][col] = blank_count

        return invalids

    def _generate_quality_observations(
        self,
        df: pd.DataFrame,
        total_rows: int,
        date_cols: List[str],
        date_range_info: Dict[str, Any],
        route_cols: List[str],
        route_info: Dict[str, Any],
        passenger_fields: List[str],
        invalid_values: Dict[str, Any]
    ) -> List[str]:
        """Synthesizes structural observations, caveats, and target viability conclusions."""
        obs = []

        if total_rows == 0:
            obs.append("CRITICAL: The dataset contains 0 records.")
            return obs

        # Temporal observations
        if not date_cols:
            obs.append("WARNING: No explicit date or timestamp column detected.")
        else:
            obs.append(f"Temporal span: {date_range_info.get('min_date')} to {date_range_info.get('max_date')} ({date_range_info.get('total_days_span')} days).")
            obs.append(f"Inferred temporal granularity: {date_range_info.get('inferred_temporal_resolution')}.")

        # Route observations
        if not route_cols:
            obs.append("WARNING: No route identification field detected.")
        else:
            obs.append(f"Route cardinality: {route_info.get('unique_routes_count')} distinct transit routes identified.")

        # Passenger & Target assessment
        if not passenger_fields:
            obs.append("CRITICAL: No passenger, ridership, or occupancy column detected. Target modeling cannot proceed without demand data.")
        else:
            obs.append(f"Candidate demand fields detected: {', '.join(passenger_fields)}.")

        # Check for individual bus capacity/occupancy capability
        bus_cols = [c for c in df.columns if any(k in str(c).lower() for k in ("bus", "vehicle", "bus_no", "reg_no", "vehicle_id"))]
        capacity_cols = [c for c in df.columns if any(k in str(c).lower() for k in ("capacity", "seats", "max_pax"))]

        if not bus_cols or not capacity_cols:
            obs.append(
                "TARGET LIMITATION: Dataset lacks individual vehicle IDs or vehicle capacity telemetry. "
                "Predicting individual bus occupancy percentage directly from this dataset is NOT supported. "
                "RECOMMENDATION: Target Route-Level Passenger Demand or Trip-Level Demand instead."
            )
        else:
            obs.append("Individual vehicle and capacity indicators detected. Bus-level occupancy prediction may be feasible.")

        # Invalids check
        if invalid_values.get("negative_numeric_counts"):
            obs.append(f"DATA HYGIENE: Found negative values in columns: {list(invalid_values['negative_numeric_counts'].keys())}.")

        return obs

    def generate_markdown_report(self) -> str:
        """Formats the inspection results into GitHub-flavored Markdown."""
        if not self.inspection_results:
            raise DatasetInspectionError("No inspection has been run yet. Call inspect() first.")

        r = self.inspection_results
        md = []
        md.append(f"# Historical Transit Dataset Inspection Report")
        md.append(f"**Target File**: `{r['filename']}` ({r['filesize_mb']} MB)")
        md.append(f"**Location**: `{r['filepath']}`")
        md.append(f"**Dimensions**: {r['dimensions']['rows']:,} rows × {r['dimensions']['columns']} columns\n")

        md.append("## 1. Column Inventory & Data Types")
        md.append("| Column Name | Inferred Data Type | Null Count | Null % |")
        md.append("|---|---|---|---|")
        for col in r["columns"]:
            dtype = r["data_types"].get(col, "unknown")
            null_info = r["missing_values"]["per_column"].get(col, {"count": 0, "percentage": 0.0})
            md.append(f"| `{col}` | `{dtype}` | {null_info['count']:,} | {null_info['percentage']}% |")
        md.append("")

        md.append("## 2. Temporal Analysis")
        d_info = r["date_range"]
        md.append(f"- **Detected Date Columns**: `{d_info.get('detected_columns')}`")
        md.append(f"- **Start Date**: `{d_info.get('min_date')}`")
        md.append(f"- **End Date**: `{d_info.get('max_date')}`")
        md.append(f"- **Span**: `{d_info.get('total_days_span')}` calendar days")
        md.append(f"- **Inferred Granularity**: `{d_info.get('inferred_temporal_resolution')}`\n")

        md.append("## 3. Route Diversity")
        rt_info = r["route_information"]
        md.append(f"- **Detected Route Fields**: `{rt_info.get('detected_columns')}`")
        md.append(f"- **Unique Route IDs**: {rt_info.get('unique_routes_count')}")
        md.append(f"- **Sample Routes**: `{rt_info.get('sample_routes')}`\n")

        md.append("## 4. Passenger & Ridership Metrics")
        if r["passenger_fields"]:
            for col, stats in r["passenger_fields"].items():
                if "mean" in stats:
                    md.append(f"### Field: `{col}`")
                    md.append(f"- **Min / Max**: {stats['min']} / {stats['max']}")
                    md.append(f"- **Mean ± Std**: {stats['mean']} ± {stats['std']}")
                    md.append(f"- **Median**: {stats['median']}\n")
                else:
                    md.append(f"- **Field `{col}`**: Non-numeric ({stats.get('unique_count')} unique values)")
        else:
            md.append("> [!WARNING]\n> No passenger or demand related columns were detected.\n")

        md.append("## 5. Data Hygiene & Anomaly Audit")
        md.append(f"- **Duplicate Rows**: {r['duplicate_rows']['count']:,} ({r['duplicate_rows']['percentage']}%)")
        inv = r["invalid_values"]
        if inv.get("negative_numeric_counts"):
            md.append(f"- **Negative Numbers**: `{inv['negative_numeric_counts']}`")
        if inv.get("infinite_values"):
            md.append(f"- **Infinities**: `{inv['infinite_values']}`")
        if inv.get("blank_or_whitespace_strings"):
            md.append(f"- **Blank Strings**: `{inv['blank_or_whitespace_strings']}`")
        md.append("")

        md.append("## 6. Strategic Observations & Target Recommendation")
        for obs in r["quality_observations"]:
            md.append(f"- {obs}")

        return "\n".join(md)
