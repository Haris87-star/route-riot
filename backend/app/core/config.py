"""
Route Riot - Backend Configuration Settings
Manages environment variables, database path, and system-wide settings.
"""

import os
from typing import List, Union
from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    # Application Info
    APP_NAME: str = "Route Riot Core Transit API"
    ENVIRONMENT: str = "development"
    DEBUG: bool = True
    VERSION: str = "1.1.0"
    API_V1_STR: str = "/api/v1"

    @field_validator("DEBUG", mode="before")
    @classmethod
    def validate_debug(cls, v):
        if isinstance(v, str):
            if v.lower() in ("true", "1", "yes", "t", "dev", "development"):
                return True
            if v.lower() in ("false", "0", "no", "f", "release", "prod", "production"):
                return False
        return v

    # Server Bind
    HOST: str = "0.0.0.0"
    PORT: int = 8000

    # CORS Configuration
    BACKEND_CORS_ORIGINS: List[str] = [
        "http://localhost:3000",
        "http://localhost:8000",
        "http://127.0.0.1:8000",
        "http://localhost:8080",
        "*",
    ]

    @field_validator("BACKEND_CORS_ORIGINS", mode="before")
    @classmethod
    def assemble_cors_origins(cls, v: Union[str, List[str]]) -> List[str]:
        if isinstance(v, str) and not v.startswith("["):
            return [i.strip() for i in v.split(",")]
        elif isinstance(v, (list, str)):
            return v
        raise ValueError(v)

    # Database Configuration (SQLite default)
    # Using standard SQLite URL with thread-safety for FastAPI workers
    DATABASE_URL: str = "sqlite:///./route_riot.db"

    # Data Retention & Operational Policies
    KEEP_ONLY_LATEST_STATE: bool = True
    ENABLE_DETECTION_ARCHIVE: bool = False  # Do not repeatedly store live footage / detections unless explicitly enabled

    # Default Fleet Fallback Capacity
    DEFAULT_BUS_CAPACITY: int = 50

    # Camera Edge Configuration
    DEFAULT_CAMERA_INDEX: int = 0
    CAMERA_BACKEND_API: str = "DSHOW"  # "DSHOW", "MSMF", or "ANY"

    # Edge Security and Admin Authentication
    ADMIN_API_KEY: str = "route_riot_admin_secret_token_2026"
    SENSOR_INGEST_API_KEY: str = "dev_sensor_secret_key_12345"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore"
    )


settings = Settings()
