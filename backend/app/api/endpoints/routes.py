"""
Route Riot - Transit Routes Endpoint
GET /routes
"""

from typing import List
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.route import RouteResponse
from backend.app.repositories.route_repository import route_repo

router = APIRouter(tags=["Transit Routes"])


@router.get(
    "/routes",
    response_model=List[RouteResponse],
    summary="List All Active Transit Routes"
)
def list_routes(db: Session = Depends(get_db)):
    """
    Returns active transit line corridors with active fleet counts and stop details.
    """
    routes = route_repo.list_routes(db)
    results = []
    for r in routes:
        results.append(
            RouteResponse(
                id=r.id,
                code=r.code,
                name=r.name,
                description=r.description,
                mode=r.mode,
                start_stop=r.start_stop,
                end_stop=r.end_stop,
                total_stops=r.total_stops,
                is_active=r.is_active,
                active_buses_count=len(r.buses),
                created_at=r.created_at
            )
        )
    return results
