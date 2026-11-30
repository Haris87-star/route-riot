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

    # Centralized JWT Authentication
    JWT_SECRET_KEY: str = "route_riot_super_secure_jwt_secret_key_change_in_production_2026"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 14
    EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS: int = 24
    PASSWORD_RESET_TOKEN_EXPIRE_HOURS: int = 1

    # Brute-force & Rate Limiting Policies
    AUTH_RATE_LIMIT_MAX_ATTEMPTS: int = 5
    AUTH_RATE_LIMIT_LOCKOUT_MINUTES: int = 15

    # Protected Server-Side Administrator Access Key
    ADMIN_ACCESS_KEY: str = "RR-ADMIN-SECURE-KEY-2026-X99"
    ADMIN_ACCESS_KEY_HASH: str = ""

    # Real Configurable SMTP Configuration
    SMTP_ENABLED: bool = False
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_EMAIL: str = "no-reply@routeriot.bmtc.gov.in"
    SMTP_FROM_NAME: str = "Route Riot Transit Security"
    SMTP_TLS: bool = True
    FRONTEND_BASE_URL: str = "http://localhost:3000"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore"
    )


settings = Settings()
