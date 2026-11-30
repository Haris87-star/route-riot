"""
Route Riot - Operational Analytics Summary Schemas
"""

from datetime import datetime
from typing import Optional, Dict
from pydantic import BaseModel, Field
from backend.app.schemas.occupancy import OccupancyLevel


class AnalyticsSummaryResponse(BaseModel):
    total_active_buses: int = Field(..., description="Number of buses currently operating")
    fleet_average_occupancy: float = Field(..., description="Average capacity percentage across active fleet")
    system_crowd_level: OccupancyLevel = Field(..., description="System-wide crowding classification")
    total_routes: int = Field(..., description="Total active transit routes")
    crowd_breakdown: Dict[str, int] = Field(..., description="Distribution of buses by crowd category")
    most_crowded_bus: Optional[str] = None
    least_crowded_bus: Optional[str] = None
    generated_at: datetime
