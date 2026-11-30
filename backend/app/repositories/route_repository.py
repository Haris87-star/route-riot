"""
Route Riot - Transit Route Repository
"""

from typing import List, Optional
from sqlalchemy.orm import Session, selectinload
from sqlalchemy import select
from backend.app.models.route import Route


class RouteRepository:
    def list_routes(self, db: Session, limit: Optional[int] = None) -> List[Route]:
        stmt = select(Route).options(selectinload(Route.buses))
        if limit is not None:
            stmt = stmt.limit(limit)
        return list(db.scalars(stmt).all())

    def get_by_code(self, db: Session, code: str) -> Optional[Route]:
        stmt = select(Route).where(Route.code == code)
        return db.scalars(stmt).first()

    def get_by_id(self, db: Session, route_id: int) -> Optional[Route]:
        stmt = select(Route).where(Route.id == route_id).options(selectinload(Route.buses))
        return db.scalars(stmt).first()

    def create_route(self, db: Session, code: str, name: str, description: Optional[str] = None) -> Route:
        route = Route(code=code, name=name, description=description)
        db.add(route)
        db.flush()
        db.refresh(route)
        return route


route_repo = RouteRepository()
