"""
Route Riot - Machine Learning Subsystem Configuration
Configurable settings for historical BMTC dataset processing,
training pipelines, and model artifacts.
"""

from pathlib import Path
import os

# Base paths
ML_ROOT = Path(__file__).resolve().parent.parent
PROJECT_ROOT = ML_ROOT.parent

# Dataset paths
DEFAULT_RAW_DIR = ML_ROOT / "dataset" / "raw"
DEFAULT_PROCESSED_DIR = ML_ROOT / "dataset" / "processed"
DEFAULT_ARTIFACTS_DIR = ML_ROOT / "artifacts"

# Configurable paths (via environment variables or defaults)
DATASET_PATH = os.getenv("BMTC_DATASET_PATH", str(DEFAULT_RAW_DIR))
PROCESSED_DATA_PATH = os.getenv("BMTC_PROCESSED_PATH", str(DEFAULT_PROCESSED_DIR / "bmtc_cleaned.parquet"))
ARTIFACTS_DIR = Path(os.getenv("ML_ARTIFACTS_DIR", str(DEFAULT_ARTIFACTS_DIR)))

# Ensure target directories exist
DEFAULT_RAW_DIR.mkdir(parents=True, exist_ok=True)
DEFAULT_PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
ARTIFACTS_DIR.mkdir(parents=True, exist_ok=True)

# Training configurations
RANDOM_SEED = 42
TRAIN_RATIO = 0.70
VAL_RATIO = 0.15
TEST_RATIO = 0.15

# Supported file extensions for BMTC records
SUPPORTED_EXTENSIONS = [".csv", ".xlsx", ".xls"]
