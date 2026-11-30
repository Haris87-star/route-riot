"""
Route Riot - Occupancy & Bus Status Pydantic Schemas
Strictly validates payload structure, fields, and recalculated values.
"""

from datetime import datetime, timezone
from enum import Enum
from typing import Optional, List
from pydantic import BaseModel, Field, field_validator, ConfigDict


class OccupancyLevel(str, Enum):
    LOW = "LOW"                     # < 50%
    MODERATE = "MODERATE"           # 50% - 74.9%
    HIGH = "HIGH"                   # 75% - 94.9%
    FULL = "FULL"                   # 95% - 100%
    OVERCROWDED = "OVERCROWDED"     # > 100% (Crush load)
    UNKNOWN = "UNKNOWN"


class OccupancyCreateRequest(BaseModel):
    """
    Schema for POST /occupancy
    Accepts:
    {
      "bus_id": "RR_BUS_01",
      "source": "YOLO_CAMERA",
      "passenger_count": 35,
      "capacity": 50,
      "occupancy_percentage": 70,
      "timestamp": "ISO-8601 timestamp"
    }
    """
    bus_id: str = Field(..., description="Unique transit bus identifier (e.g. 'RR_BUS_01')")
    source: str = Field(default="YOLO_CAMERA", description="Data source (e.g. 'YOLO_CAMERA', 'SENSOR', 'MANUAL')")
    passenger_count: int = Field(..., ge=0, description="Measured passenger headcount (non-negative)")
    capacity: int = Field(..., gt=0, description="Legal vehicle capacity (must be greater than 0)")
    occupancy_percentage: Optional[float] = Field(None, ge=0.0, description="Client-computed percentage (recalculated by backend)")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="ISO-8601 measurement timestamp")

    @field_validator("bus_id")
    @classmethod
    def validate_bus_id(cls, v: str) -> str:
        s = v.strip()
        if not s:
            raise ValueError("bus_id cannot be blank or empty string")
        return s

    @field_validator("source")
    @classmethod
    def validate_source(cls, v: str) -> str:
        s = v.strip().upper()
        if not s:
            return "YOLO_CAMERA"
        return s


class OccupancyUpdateResponse(BaseModel):
    """Response returned upon successful POST /occupancy processing."""
    status: str = "success"
    bus_id: str
    passenger_count: int
    capacity: int
    occupancy_percentage: float
    occupancy_status: OccupancyLevel
    is_overcrowded: bool
    recalculation_discrepancy: bool = False
    source: str
    recorded_at: datetime
    message: str


class BusStatusResponse(BaseModel):
    """Schema returned by GET /bus-status and GET /bus-status/{bus_id}."""
    bus_id: str
    license_plate: Optional[str] = None
    model_name: str
    route_code: Optional[str] = None
    route_name: Optional[str] = None
    capacity: int
    passenger_count: int
    occupancy_percentage: float
    occupancy_status: OccupancyLevel
    is_overcrowded: bool
    source: str
    bus_operational_status: str
    last_updated: datetime

    model_config = ConfigDict(from_attributes=True)
