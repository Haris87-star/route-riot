"""
Route Riot - Health Check Schema
"""

from datetime import datetime, timezone
from typing import Dict
from pydantic import BaseModel, Field


class HealthResponse(BaseModel):
    status: str = Field(default="ok", description="Overall system health status ('ok' or 'degraded')")
    environment: str = Field(default="development", description="Current execution environment")
    version: str = Field(default="1.1.0", description="API semantic version")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="Server UTC time")
    services: Dict[str, str] = Field(
        default_factory=lambda: {"database": "connected", "ai_predictor": "ready"},
        description="Individual subsystem health metrics"
    )
