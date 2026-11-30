"""
Route Riot - Latest Prediction State ORM Model
Retains exclusively the latest forecasted crowding state per bus.
"""

from datetime import datetime, timezone
from sqlalchemy import String, Integer, Float, DateTime
from sqlalchemy.orm import Mapped, mapped_column
from backend.app.database.session import Base


class LatestPrediction(Base):
    __tablename__ = "latest_predictions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    bus_id: Mapped[str] = mapped_column(String(64), unique=True, index=True, nullable=False)

    predicted_occupancy_percentage: Mapped[float] = mapped_column(Float, nullable=False)
    predicted_status: Mapped[str] = mapped_column(String(32), default="LOW", nullable=False)
    confidence: Mapped[float] = mapped_column(Float, default=0.90, nullable=False)
    horizon_hours: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    recommendation: Mapped[str] = mapped_column(String(255), default="Optimal boarding conditions", nullable=False)
    model_version: Mapped[str] = mapped_column(String(64), default="xgboost_v1.0", nullable=False)

    generated_at: Mapped[datetime] = mapped_column(
        DateTime, default=lambda: datetime.now(timezone.utc), nullable=False
    )
