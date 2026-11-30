"""
Route Riot - Prediction Endpoints
POST /predict
POST /predict/batch
"""

from typing import Dict, List
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.prediction import PredictionRequest, PredictionResponse
from backend.app.services.prediction_service import prediction_service

router = APIRouter(tags=["AI Crowding Predictions"])


class BatchPredictionRequest(BaseModel):
    routes: List[str] = Field(..., description="List of BMTC route codes serving a bus stop")
    horizon_hours: int = Field(default=4, ge=1, le=24)


@router.post(
    "/predict",
    response_model=PredictionResponse,
    summary="Predict Future Bus Occupancy"
)
def predict_occupancy(
    request: PredictionRequest,
    db: Session = Depends(get_db)
):
    """
    Generates time-series passenger volume forecasts and commuter recommendations
    from the trained BMTC XGBoost model over the requested horizon window.
    """
    return prediction_service.generate_prediction(db, request)


@router.post(
    "/predict/batch",
    summary="Predict Future Occupancy for All Routes at a Bengaluru Bus Stop"
)
def predict_routes_batch(
    request: BatchPredictionRequest,
    db: Session = Depends(get_db)
) -> Dict[str, PredictionResponse]:
    """Runs the real trained BMTC XGBoost model for every route code connected to a stop."""
    results: Dict[str, PredictionResponse] = {}
    for route_code in request.routes[:12]:
        cleaned = route_code.strip()
        if not cleaned:
            continue
        req = PredictionRequest(
            route_id=cleaned.replace("-", "").upper(),
            horizon_hours=request.horizon_hours,
        )
        results[cleaned] = prediction_service.generate_prediction(db, req)
    return results
