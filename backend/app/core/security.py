"""
Route Riot - Security and Authentication Module
Provides API Key verification for edge ingestion and token verification helpers.
"""

from typing import Optional
from fastapi import Security, HTTPException, status
from fastapi.security.api_key import APIKeyHeader
from backend.app.core.config import settings

API_KEY_HEADER = APIKeyHeader(name="X-API-KEY", auto_error=False)


async def verify_sensor_api_key(
    api_key: Optional[str] = Security(API_KEY_HEADER)
) -> str:
    """
    Validates edge IoT sensor and Computer Vision ingest requests via API key.
    """
    if not api_key or api_key != settings.SENSOR_INGEST_API_KEY:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: Invalid or missing X-API-KEY authentication header"
        )
    return api_key
