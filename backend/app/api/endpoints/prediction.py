"""
Route Riot - Crowding Prediction Endpoints
Provides machine-learning driven forecasts of passenger volume and rush-hour spikes.
"""

from typing import Optional
from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from backend.app.database.session import get_db
from backend.app.schemas.prediction import RoutePredictionResponse
from backend.app.services.prediction_service import prediction_service

router = APIRouter(prefix="/prediction", tags=["Machine Learning Predictions"])


@router.get("/route/{route_id}", response_model=RoutePredictionResponse, summary="Get Route Crowding Forecast")
async def get_route_crowding_forecast(
    route_id: int,
    stop_id: Optional[int] = Query(None, description="Optional stop ID to refine forecast"),
    horizon_hours: int = Query(6, ge=1, le=24, description="Forecast window in hours"),
    db: AsyncSession = Depends(get_db)
):
    """
    Returns time-series occupancy forecasts for a transit route over the specified horizon.
    Used by the mobile client to render crowding timeline charts and recommend best departure times.
    """
    return await prediction_service.get_route_prediction(
        db, route_id=route_id, stop_id=stop_id, horizon_hours=horizon_hours
    )
