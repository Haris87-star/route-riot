"""
Route Riot - Latest Occupancy State ORM Model
Retains exclusively the latest operational state per bus, satisfying:
- 'Keep only the latest operational state by default.'
- 'Do not permanently store raw camera footage.'
- 'Do not repeatedly store every live detection unless explicitly enabled for testing.'
"""

from datetime import datetime, timezone
from typing import Optional
from sqlalchemy import String, Integer, Float, ForeignKey, DateTime
from sqlalchemy.orm import Mapped, mapped_column, relationship
from backend.app.database.session import Base


class LatestOccupancy(Base):
    __tablename__ = "latest_occupancy"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    bus_id: Mapped[str] = mapped_column(String(64), ForeignKey("buses.bus_id", ondelete="CASCADE"), unique=True, index=True, nullable=False)

    source: Mapped[str] = mapped_column(String(64), default="YOLO_CAMERA", nullable=False)
    passenger_count: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    capacity: Mapped[int] = mapped_column(Integer, default=50, nullable=False)
    
    # Recalculated by backend
    occupancy_percentage: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    reported_percentage: Mapped[Optional[float]] = mapped_column(Float, nullable=True)  # Client provided value
    occupancy_status: Mapped[str] = mapped_column(String(32), default="LOW", nullable=False)  # LOW, MODERATE, HIGH, FULL, OVERCROWDED

    timestamp: Mapped[datetime] = mapped_column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, default=lambda: datetime.now(timezone.utc), onupdate=lambda: datetime.now(timezone.utc), nullable=False
    )

    # Relationships
    bus: Mapped["Bus"] = relationship("Bus", back_populates="latest_occupancy")  # type: ignore
