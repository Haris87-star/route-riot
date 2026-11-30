"""
Route Riot - Transit Route Pydantic Schemas
"""

from datetime import datetime
from typing import Optional, List
from pydantic import BaseModel, Field, ConfigDict


class RouteBase(BaseModel):
    code: str = Field(..., description="Route code (e.g. 'M104')")
    name: str = Field(..., description="Full route corridor name")
    description: Optional[str] = None
    mode: str = "bus"
    start_stop: str = "Terminal North"
    end_stop: str = "Downtown Station"
    total_stops: int = 12
    is_active: bool = True


class RouteResponse(RouteBase):
    id: int
    active_buses_count: int = 0
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
