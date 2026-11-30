"""
Route Riot - Bus Status Endpoints
GET /bus-status
GET /bus-status/{bus_id}
"""

from typing import List
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.occupancy import BusStatusResponse
from backend.app.services.occupancy_service import occupancy_service

router = APIRouter(tags=["Bus Status"])


@router.get(
    "/bus-status",
    response_model=List[BusStatusResponse],
    summary="Get Status for All Fleet Buses"
)
def get_all_bus_statuses(db: Session = Depends(get_db)):
    """
    Returns the latest operational occupancy status, route assignment,
    and capacity metrics for all active buses.
    """
    return occupancy_service.list_all_bus_statuses(db)


@router.get(
    "/bus-status/{bus_id}",
    response_model=BusStatusResponse,
    summary="Get Status for Specific Bus"
)
def get_single_bus_status(bus_id: str, db: Session = Depends(get_db)):
    """
    Retrieves the latest operational state for a specific vehicle by bus_id.
    """
    return occupancy_service.get_bus_status(db, bus_id)
