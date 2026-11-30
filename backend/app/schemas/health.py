"""
Route Riot - Health Check Schema
"""

from datetime import datetime, timezone
from typing import Dict, Any, Optional
from pydantic import BaseModel, Field


class HealthResponse(BaseModel):
    status: str = Field(default="ok", description="Overall system health status ('ok' or 'degraded')")
    environment: str = Field(default="development", description="Current execution environment")
    version: str = Field(default="1.1.0", description="API semantic version")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="Server UTC time")
    uptime_seconds: float = Field(default=0.0, description="Server process uptime in seconds")
    services: Dict[str, Any] = Field(
        default_factory=dict,
        description="Individual subsystem health metrics"
    )
