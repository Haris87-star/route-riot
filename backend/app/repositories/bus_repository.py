"""
Route Riot - Bus & Latest Occupancy Repository
Direct database operations for buses and singular latest occupancy records.
"""

import logging
from typing import List, Optional, Dict, Any
from datetime import datetime, timezone
from sqlalchemy.orm import Session, joinedload
from sqlalchemy import select

from backend.app.models.bus import Bus
from backend.app.models.occupancy import LatestOccupancy
from backend.app.models.route import Route

logger = logging.getLogger("route_riot.backend.repository")


def _normalize_dt(dt: Optional[datetime]) -> datetime:
    """Safely converts naive or timezone-aware datetime to UTC-aware datetime for comparison."""
    if dt is None:
        return datetime.now(timezone.utc)
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


class BusRepository:
    def get_by_bus_id(self, db: Session, bus_id: str) -> Optional[Bus]:
        stmt = select(Bus).where(Bus.bus_id == bus_id).options(joinedload(Bus.route), joinedload(Bus.latest_occupancy))
        return db.scalars(stmt).first()

    def ensure_bus_exists(self, db: Session, bus_id: str, capacity: int = 50) -> Bus:
        """Finds existing bus or automatically provisions a new fleet vehicle record."""
        bus = self.get_by_bus_id(db, bus_id)
        if not bus:
            bus = Bus(
                bus_id=bus_id,
                capacity=capacity,
                status="ACTIVE",
                model_name="Standard Transit Unit"
            )
            db.add(bus)
            db.flush()
        elif bus.capacity != capacity and capacity > 0:
            bus.capacity = capacity
            db.flush()
        return bus

    def list_all_buses(self, db: Session) -> List[Bus]:
        stmt = select(Bus).options(joinedload(Bus.route), joinedload(Bus.latest_occupancy))
        return list(db.scalars(stmt).all())

    def upsert_latest_occupancy(
        self,
        db: Session,
        bus_id: str,
        source: str,
        passenger_count: int,
        capacity: int,
        computed_pct: float,
        reported_pct: Optional[float],
        status: str,
        timestamp: datetime
    ) -> tuple[LatestOccupancy, bool]:
        """
        Guarantees that only the single latest operational state is retained per bus.
        Updates in-place if a record exists; creates one if absent.
        Protects against out-of-order/stale readings overwriting newer measurements.
        Returns: (record, is_stale)
        """
        # Ensure parent bus exists
        bus = self.ensure_bus_exists(db, bus_id=bus_id, capacity=capacity)

        stmt = select(LatestOccupancy).where(LatestOccupancy.bus_id == bus_id)
        rec = db.scalars(stmt).first()

        now = datetime.now(timezone.utc)
        if rec:
            norm_incoming = _normalize_dt(timestamp)
            norm_existing = _normalize_dt(rec.timestamp)
            if norm_incoming < norm_existing:
                logger.warning(
                    f"[BusRepository] Stale/out-of-order reading for bus {bus_id}: "
                    f"incoming ({norm_incoming.isoformat()}) is older than recorded latest ({norm_existing.isoformat()}). "
                    f"Discarding update."
                )
                return rec, True

            rec.source = source
            rec.passenger_count = passenger_count
            rec.capacity = capacity
            rec.occupancy_percentage = computed_pct
            rec.reported_percentage = reported_pct
            rec.occupancy_status = status
            rec.timestamp = timestamp
            rec.updated_at = now
            bus.latest_occupancy = rec
            db.flush()
            db.refresh(rec)
            return rec, False
        else:
            rec = LatestOccupancy(
                bus_id=bus_id,
                source=source,
                passenger_count=passenger_count,
                capacity=capacity,
                occupancy_percentage=computed_pct,
                reported_percentage=reported_pct,
                occupancy_status=status,
                timestamp=timestamp,
                updated_at=now
            )
            db.add(rec)
            bus.latest_occupancy = rec
            db.flush()
            db.refresh(rec)
            return rec, False

    def get_latest_occupancy(self, db: Session, bus_id: str) -> Optional[LatestOccupancy]:
        stmt = select(LatestOccupancy).where(LatestOccupancy.bus_id == bus_id)
        return db.scalars(stmt).first()


bus_repo = BusRepository()
