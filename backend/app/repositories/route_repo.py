"""
Route Riot - Route & Vehicle Repository
"""

from typing import List, Optional
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from sqlalchemy.orm import selectinload
from backend.app.models.route import Route, Stop, RouteStop
from backend.app.models.vehicle import Vehicle
from backend.app.repositories.base import BaseRepository


class RouteRepository(BaseRepository[Route]):
    def __init__(self):
        super().__init__(Route)

    async def get_with_details(self, db: AsyncSession, route_id: int) -> Optional[Route]:
        query = (
            select(Route)
            .where(Route.id == route_id)
            .options(
                selectinload(Route.route_stops).joinedload(RouteStop.stop),
                selectinload(Route.vehicles)
            )
        )
        result = await db.execute(query)
        return result.scalars().first()

    async def get_by_code(self, db: AsyncSession, code: str) -> Optional[Route]:
        result = await db.execute(select(Route).where(Route.code == code))
        return result.scalars().first()

    async def list_active_routes(self, db: AsyncSession) -> List[Route]:
        query = (
            select(Route)
            .where(Route.is_active == True)
            .options(selectinload(Route.route_stops), selectinload(Route.vehicles))
        )
        result = await db.execute(query)
        return list(result.scalars().all())


class VehicleRepository(BaseRepository[Vehicle]):
    def __init__(self):
        super().__init__(Vehicle)

    async def get_by_identifier(self, db: AsyncSession, identifier: str) -> Optional[Vehicle]:
        result = await db.execute(select(Vehicle).where(Vehicle.identifier == identifier))
        return result.scalars().first()

    async def list_by_route(self, db: AsyncSession, route_id: int) -> List[Vehicle]:
        result = await db.execute(select(Vehicle).where(Vehicle.route_id == route_id))
        return list(result.scalars().all())


route_repo = RouteRepository()
vehicle_repo = VehicleRepository()
