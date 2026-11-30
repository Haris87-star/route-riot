"""
Route Riot - Transit Bus ORM Model
"""

from datetime import datetime, timezone
from typing import Optional
from sqlalchemy import String, Integer, ForeignKey, DateTime
from sqlalchemy.orm import Mapped, mapped_column, relationship, foreign
from backend.app.database.session import Base


class Bus(Base):
    __tablename__ = "buses"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    bus_id: Mapped[str] = mapped_column(String(64), unique=True, index=True, nullable=False)  # e.g., "RR_BUS_01"
    license_plate: Mapped[Optional[str]] = mapped_column(String(32), nullable=True)
    model_name: Mapped[str] = mapped_column(String(64), default="Electric City Transit", nullable=False)
    capacity: Mapped[int] = mapped_column(Integer, default=50, nullable=False)
    status: Mapped[str] = mapped_column(String(32), default="ACTIVE", nullable=False)  # ACTIVE, MAINTENANCE, IDLE

    route_id: Mapped[Optional[int]] = mapped_column(ForeignKey("routes.id", ondelete="SET NULL"), nullable=True)

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=lambda: datetime.now(timezone.utc), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, default=lambda: datetime.now(timezone.utc), onupdate=lambda: datetime.now(timezone.utc), nullable=False
    )

    # Relationships
    route: Mapped[Optional["Route"]] = relationship("Route", back_populates="buses")  # type: ignore
    latest_occupancy: Mapped[Optional["LatestOccupancy"]] = relationship(  # type: ignore
        "LatestOccupancy",
        back_populates="bus",
        uselist=False,
        primaryjoin="Bus.bus_id == foreign(LatestOccupancy.bus_id)",
        cascade="all, delete-orphan"
    )
