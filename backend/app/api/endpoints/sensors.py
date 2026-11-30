"""
Route Riot - Edge Sensor & Computer Vision Ingestion Endpoints
Secure gateway receiving passenger entry/exit passage events from edge devices.
"""

from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from backend.app.database.session import get_db
from backend.app.core.security import verify_sensor_api_key
from backend.app.schemas.sensor import SensorEventIngest, SensorIngestResponse
from backend.app.services.occupancy_service import occupancy_service

router = APIRouter(prefix="/sensors", tags=["Edge Ingestion & Sensors"])


@router.post(
    "/ingest",
    response_model=SensorIngestResponse,
    status_code=status.HTTP_200_OK,
    summary="Ingest Edge Camera / Sensor Event",
    dependencies=[Depends(verify_sensor_api_key)]
)
async def ingest_sensor_event(
    event: SensorEventIngest,
    db: AsyncSession = Depends(get_db)
):
    """
    Ingest a real-time event from edge computer vision cameras (PASSENGER_IN / PASSENGER_OUT)
    or future physical hardware tripwire sensors.
    Protected by X-API-KEY header authentication.
    """
    return await occupancy_service.ingest_sensor_event(db, event)
