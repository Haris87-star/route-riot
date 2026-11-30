"""
Route Riot - Occupancy Repository
"""

from typing import List, Optional
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc
from backend.app.models.occupancy import OccupancyLog
from backend.app.models.vehicle import Vehicle
from backend.app.repositories.base import BaseRepository


class OccupancyRepository(BaseRepository[OccupancyLog]):
    def __init__(self):
        super().__init__(OccupancyLog)

    async def get_latest_by_vehicle(self, db: AsyncSession, vehicle_id: int) -> Optional[OccupancyLog]:
        query = (
            select(OccupancyLog)
            .where(OccupancyLog.vehicle_id == vehicle_id)
            .order_by(desc(OccupancyLog.recorded_at))
            .limit(1)
        )
        result = await db.execute(query)
        return result.scalars().first()

    async def get_vehicle_history(
        self, db: AsyncSession, vehicle_id: int, limit: int = 50
    ) -> List[OccupancyLog]:
        query = (
            select(OccupancyLog)
            .where(OccupancyLog.vehicle_id == vehicle_id)
            .order_by(desc(OccupancyLog.recorded_at))
            .limit(limit)
        )
        result = await db.execute(query)
        return list(result.scalars().all())

    async def get_all_active_vehicles_latest(self, db: AsyncSession) -> List[Vehicle]:
        query = select(Vehicle).where(Vehicle.status == "active")
        result = await db.execute(query)
        return list(result.scalars().all())


occupancy_repo = OccupancyRepository()
