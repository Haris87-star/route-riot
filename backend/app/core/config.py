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
    def assemble_cors_origins(cls, v: Any) -> List[str]:
        if isinstance(v, str):
            v_str = v.strip()
            if v_str.startswith("["):
                import json
                try:
                    parsed = json.loads(v_str)
                    if isinstance(parsed, list):
                        return [str(i).strip() for i in parsed]
                except Exception:
                    pass
            return [i.strip() for i in v_str.split(",") if i.strip()]
        elif isinstance(v, list):
            return [str(i).strip() for i in v]
        return ["*"]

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
    ADMIN_API_KEY: str = ""  # [DEPRECATED] Static admin key removed; human operations require JWT RBAC
    SENSOR_INGEST_API_KEY: str = "dev_sensor_secret_key_12345"  # Overridden by .env in production

    # Centralized JWT Authentication
    JWT_SECRET_KEY: str = "dev_jwt_secret_key_minimum_32_characters_for_local_development_only"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 14
    EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS: int = 24
    PASSWORD_RESET_TOKEN_EXPIRE_HOURS: int = 1

    # Brute-force & Rate Limiting Policies
    AUTH_RATE_LIMIT_MAX_ATTEMPTS: int = 5
    AUTH_RATE_LIMIT_LOCKOUT_MINUTES: int = 15

    # Protected Server-Side Administrator Access Key
    ADMIN_ACCESS_KEY: str = "RR-ADMIN-DEV-KEY-OVERRIDDEN-BY-ENV-PROD"
    ADMIN_ACCESS_KEY_HASH: str = ""

    # Real Configurable SMTP Configuration
    SMTP_ENABLED: bool = False
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_EMAIL: str = "no-reply@routeriot.local"
    SMTP_FROM_NAME: str = "Route Riot Transit Services"
    SMTP_TLS: bool = True
    FRONTEND_BASE_URL: str = "http://localhost:3000"

    def validate_production_secrets(self) -> None:
        """
        Explicit startup validation for missing, placeholder or insecure secrets in production.
        Prevents booting production with publicly known defaults or placeholder values.
        """
        if self.ENVIRONMENT.lower() == "production":
            insecure_placeholders = {
                "route_riot_super_secure_jwt_secret_key_change_in_production_2026",
                "CHANGE_THIS_TO_A_SECURE_RANDOM_SECRET_KEY_MINIMUM_32_BYTES_2026",
                "dev_jwt_secret_key_minimum_32_characters_for_local_development_only",
                "RR-ADMIN-SECURE-KEY-2026-X99",
                "RR-ADMIN-SECURE-KEY-CHANGE-IN-PROD-2026",
                "RR-ADMIN-DEV-KEY-OVERRIDDEN-BY-ENV-PROD",
                "dev_sensor_secret_key_12345",
                "route_riot_admin_secret_token_2026",
                "dev_admin_pin_7890",
            }
            errors = []
            if not self.JWT_SECRET_KEY or len(self.JWT_SECRET_KEY) < 32 or self.JWT_SECRET_KEY in insecure_placeholders:
                errors.append("JWT_SECRET_KEY must be a unique, cryptographically strong secret of at least 32 characters in production.")
            if not self.ADMIN_ACCESS_KEY or self.ADMIN_ACCESS_KEY in insecure_placeholders:
                errors.append("ADMIN_ACCESS_KEY must be a unique secure key in production.")
            if not self.SENSOR_INGEST_API_KEY or self.SENSOR_INGEST_API_KEY in insecure_placeholders:
                errors.append("SENSOR_INGEST_API_KEY must be uniquely configured for production edge ingestion.")
            if errors:
                raise ValueError(f"CRITICAL SECURITY CONFIGURATION ERROR: {'; '.join(errors)}")

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore"
    )


settings = Settings()
