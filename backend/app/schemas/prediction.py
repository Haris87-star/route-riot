"""
Route Riot - Prediction Schemas for POST /predict
Stage 8: Input/Output schemas with explicit prediction availability status
"""

from datetime import datetime, timezone
from typing import List, Optional
from pydantic import BaseModel, Field, model_validator
from backend.app.schemas.occupancy import OccupancyLevel


class PredictionRequest(BaseModel):
    """
    Input schema supporting:
    - Bus ID (optional if route_id is provided)
    - Route ID (e.g. '335E', '500D', 'KIA-8')
    - Current occupancy (optional)
    - Target time (optional)
    - Horizon hours (1 to 24)
    """
    bus_id: Optional[str] = Field(None, description="Target transit bus identifier (e.g. 'RR_BUS_01')")
    route_id: Optional[str] = Field(None, description="BMTC corridor code (e.g. '335E', '500D', 'KIA-8')")
    current_occupancy: Optional[float] = Field(None, ge=0.0, description="Current vehicle occupancy or load")
    horizon_hours: int = Field(default=1, ge=1, le=24, description="Forecast horizon in hours (1-24)")
    target_time: Optional[datetime] = Field(None, description="Optional target datetime for prediction")

    @model_validator(mode="after")
    def check_at_least_one_identifier(self):
        if not self.bus_id and not self.route_id:
            raise ValueError("Either 'bus_id' or 'route_id' must be provided for crowd prediction.")
        return self


class HourlyForecastPoint(BaseModel):
    target_hour: int
    predicted_occupancy_percentage: float
    status: OccupancyLevel
    confidence: float
    recommendation: str


class PredictionResponse(BaseModel):
    """
    Output schema reporting:
    - Predicted target value
    - Prediction horizon
    - Crowd classification
    - Model version
    - Prediction timestamp
    - Prediction availability status
    """
    bus_id: Optional[str] = None
    route_id: Optional[str] = None
    prediction_availability: str = Field(
        default="AVAILABLE",
        description="Status: 'AVAILABLE', 'UNAVAILABLE_ROUTE', 'MODEL_UNAVAILABLE', 'INSUFFICIENT_INPUTS'"
    )
    predicted_target_value: Optional[float] = Field(None, description="Predicted raw target (e.g. route passenger volume)")
    predicted_occupancy_percentage: Optional[float] = Field(None, description="Derived occupancy percentage")
    predicted_status: OccupancyLevel = OccupancyLevel.UNKNOWN
    confidence: Optional[float] = Field(None, description="Prediction confidence score")
    horizon_hours: int = 1
    recommendation: Optional[str] = None
    hourly_forecast: List[HourlyForecastPoint] = Field(default_factory=list)
    model_version: str = "RouteRiot-BMTC-v1.1"
    prediction_timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    generated_at: Optional[datetime] = None
    message: Optional[str] = None
