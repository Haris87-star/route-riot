"""
Route Riot - Prediction Service for POST /predict
Stage 8: Integrates Historical BMTC ML Engine with Explicit Availability Guardrails
"""

from datetime import datetime, timedelta, timezone
from typing import List, Optional
from sqlalchemy.orm import Session
import logging

from backend.app.schemas.prediction import (
    PredictionRequest,
    PredictionResponse,
    HourlyForecastPoint,
)
from backend.app.schemas.occupancy import OccupancyLevel
from backend.app.repositories.bus_repository import bus_repo
from backend.app.repositories.prediction_repository import pred_repo
from machine_learning.inference.predictor import transit_predictor

logger = logging.getLogger(__name__)


class PredictionService:
    """
    Coordinates transit demand forecasting.
    Consumes trained BMTC ML model artifacts and ensures explicit unavailability reporting.
    """

    def __init__(self):
        self.predictor = transit_predictor

    def generate_prediction(self, db: Session, req: PredictionRequest) -> PredictionResponse:
        now = req.target_time or datetime.now(timezone.utc)
        resolved_bus_id = req.bus_id
        resolved_route_id = req.route_id
        current_occ = req.current_occupancy

        # If bus_id is provided, look up bus and latest occupancy
        if resolved_bus_id:
            bus = bus_repo.get_by_bus_id(db, resolved_bus_id)
            if not bus:
                # Auto-provision bus
                bus = bus_repo.ensure_bus_exists(db, resolved_bus_id, capacity=50)

            # If route_id is missing, look up assigned route
            if not resolved_route_id and bus.route:
                resolved_route_id = bus.route.code
            elif not resolved_route_id:
                # Default corridor for testing if none assigned
                resolved_route_id = "335E"

            # If current occupancy is missing, fetch latest operational reading
            if current_occ is None:
                latest_occ = bus_repo.get_latest_occupancy(db, bus.bus_id)
                if latest_occ:
                    current_occ = latest_occ.occupancy_percentage

        # Reload model artifacts if needed
        if not self.predictor.is_ready:
            self.predictor.load_artifacts()

        # Call ML Predictor
        ml_result = self.predictor.predict(
            route_id=resolved_route_id,
            bus_id=resolved_bus_id,
            timestamp=now,
            current_occupancy=current_occ,
            horizon_hours=req.horizon_hours
        )

        availability = ml_result["prediction_availability"]
        status_level = OccupancyLevel(ml_result.get("crowd_classification", "UNKNOWN"))

        # If model is unavailable or route is unknown, return explicit status immediately
        if availability != "AVAILABLE":
            return PredictionResponse(
                bus_id=resolved_bus_id,
                route_id=resolved_route_id,
                prediction_availability=availability,
                predicted_target_value=None,
                predicted_occupancy_percentage=None,
                predicted_status=OccupancyLevel.UNKNOWN,
                confidence=None,
                horizon_hours=req.horizon_hours,
                recommendation=None,
                hourly_forecast=[],
                model_version=self.predictor.version,
                prediction_timestamp=datetime.now(timezone.utc),
                generated_at=datetime.now(timezone.utc),
                message=ml_result.get("message", "Prediction unavailable.")
            )

        # Generate hourly forecast points
        hourly_forecast: List[HourlyForecastPoint] = []
        base_pct = ml_result["predicted_occupancy_percentage"]

        for h in range(1, req.horizon_hours + 1):
            f_time = now + timedelta(hours=h)
            h_hour = f_time.hour
            # Diurnal adjustment relative to base target
            if 8 <= h_hour <= 9 or 17 <= h_hour <= 19:
                h_pct = min(115.0, base_pct * 1.15)
            elif 12 <= h_hour <= 14:
                h_pct = base_pct * 0.90
            elif h_hour >= 22 or h_hour <= 5:
                h_pct = max(10.0, base_pct * 0.35)
            else:
                h_pct = base_pct

            h_tier = (
                OccupancyLevel.LOW if h_pct < 50 else
                OccupancyLevel.MODERATE if h_pct < 75 else
                OccupancyLevel.HIGH if h_pct < 95 else
                OccupancyLevel.FULL
            )
            hourly_forecast.append(
                HourlyForecastPoint(
                    target_hour=h_hour,
                    predicted_occupancy_percentage=round(h_pct, 1),
                    status=h_tier,
                    confidence=0.88,
                    recommendation="Recommended departure window" if h_tier == OccupancyLevel.LOW else "Expect crowding"
                )
            )

        # Upsert latest prediction state in DB if bus_id exists
        if resolved_bus_id:
            pred_repo.upsert_prediction(
                db=db,
                bus_id=resolved_bus_id,
                predicted_pct=base_pct,
                status=status_level.value,
                confidence=ml_result.get("confidence", 0.88),
                horizon_hours=req.horizon_hours,
                recommendation=ml_result.get("recommendation", "Comfortable boarding"),
                model_version=ml_result["model_version"]
            )
            db.commit()

        return PredictionResponse(
            bus_id=resolved_bus_id,
            route_id=resolved_route_id,
            prediction_availability="AVAILABLE",
            predicted_target_value=ml_result["predicted_target_value"],
            predicted_occupancy_percentage=base_pct,
            predicted_status=status_level,
            confidence=ml_result.get("confidence", 0.88),
            horizon_hours=req.horizon_hours,
            recommendation=ml_result.get("recommendation"),
            hourly_forecast=hourly_forecast,
            model_version=ml_result["model_version"],
            prediction_timestamp=datetime.now(timezone.utc),
            generated_at=datetime.now(timezone.utc),
            message=ml_result.get("message")
        )


prediction_service = PredictionService()
