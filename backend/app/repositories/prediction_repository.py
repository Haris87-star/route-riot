"""
Route Riot - Prediction Repository
"""

from typing import Optional
from datetime import datetime, timezone
from sqlalchemy.orm import Session
from sqlalchemy import select
from backend.app.models.prediction import LatestPrediction


class PredictionRepository:
    def upsert_prediction(
        self,
        db: Session,
        bus_id: str,
        predicted_pct: float,
        status: str,
        confidence: float,
        horizon_hours: int,
        recommendation: str,
        model_version: str = "xgboost_v1.0"
    ) -> LatestPrediction:
        stmt = select(LatestPrediction).where(LatestPrediction.bus_id == bus_id)
        pred = db.scalars(stmt).first()

        now = datetime.now(timezone.utc)
        if pred:
            pred.predicted_occupancy_percentage = predicted_pct
            pred.predicted_status = status
            pred.confidence = confidence
            pred.horizon_hours = horizon_hours
            pred.recommendation = recommendation
            pred.model_version = model_version
            pred.generated_at = now
        else:
            pred = LatestPrediction(
                bus_id=bus_id,
                predicted_occupancy_percentage=predicted_pct,
                predicted_status=status,
                confidence=confidence,
                horizon_hours=horizon_hours,
                recommendation=recommendation,
                model_version=model_version,
                generated_at=now
            )
            db.add(pred)

        db.flush()
        db.refresh(pred)
        return pred

    def get_latest_prediction(self, db: Session, bus_id: str) -> Optional[LatestPrediction]:
        stmt = select(LatestPrediction).where(LatestPrediction.bus_id == bus_id)
        return db.scalars(stmt).first()


pred_repo = PredictionRepository()
