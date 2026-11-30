"""
Route Riot - Occupancy Ingestion Endpoint
POST /occupancy
"""

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.occupancy import (
    OccupancyCreateRequest,
    OccupancyUpdateResponse,
)
from backend.app.services.occupancy_service import occupancy_service
from backend.app.api.endpoints.detect import register_external_occupancy_update

router = APIRouter(tags=["Occupancy Telemetry"])


@router.post(
    "/occupancy",
    response_model=OccupancyUpdateResponse,
    status_code=status.HTTP_200_OK,
    summary="Update Bus Passenger Occupancy"
)
def update_occupancy(
    payload: OccupancyCreateRequest,
    db: Session = Depends(get_db)
):
    """
    Ingests real-time passenger occupancy updates from computer vision edge cameras.
    Recalculates occupancy on the backend rather than blindly trusting client percentages.
    Retains exclusively the latest operational state per bus.
    """
    res = occupancy_service.process_occupancy_update(db, payload)
    try:
        register_external_occupancy_update(
            bus_id=res.bus_id,
            passenger_count=res.passenger_count,
            capacity=res.capacity,
            computed_pct=res.occupancy_percentage,
            status_str=res.occupancy_status.value if hasattr(res.occupancy_status, "value") else str(res.occupancy_status),
            source=res.source or "EXTERNAL_CAMERA",
            timestamp=res.timestamp,
        )
    except Exception:
        pass
    return res
