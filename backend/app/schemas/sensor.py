"""
Route Riot - Future Hardware Sensor Data Schemas
Validated schema for POST /sensor-data (kept strictly separate from YOLO camera streams).
"""

from datetime import datetime, timezone
from typing import Optional
from pydantic import BaseModel, Field, field_validator


class SensorDataRequest(BaseModel):
    """
    Accepts:
    - Bus ID
    - Sensor ID
    - Source type
    - Distance measurement
    - Timestamp
    - Device status
    """
    bus_id: str = Field(..., description="Target transit bus identifier")
    sensor_id: str = Field(..., description="Unique physical sensor MAC/identifier")
    source_type: str = Field(..., description="Sensor class: 'IR_BEAM', 'TOF_SENSOR', 'ULTRASONIC', 'LOAD_CELL'")
    distance_measurement: Optional[float] = Field(None, description="Measured distance in centimeters / mm, or None")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="ISO-8601 reading timestamp")
    device_status: str = Field(default="ACTIVE", description="Device operational state: 'ACTIVE', 'CALIBRATING', 'DEGRADED', 'OFFLINE'")

    @field_validator("bus_id", "sensor_id", "source_type")
    @classmethod
    def not_empty_string(cls, v: str) -> str:
        s = v.strip()
        if not s:
            raise ValueError("Field cannot be empty string")
        return s


class SensorDataResponse(BaseModel):
    status: str = "success"
    bus_id: str
    sensor_id: str
    source_type: str
    acknowledged_at: datetime
    message: str = "Sensor telemetry acknowledged and recorded."
