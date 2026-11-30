"""
Route Riot - Edge Sensor & Computer Vision Ingestion Endpoints (API v1 Compatibility)
"""

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.sensor import ESP32SensorIngestRequest, HardwareStatusListResponse
from backend.app.services.sensor_service import sensor_service
from backend.app.core.security import verify_sensor_api_key, require_admin
from backend.app.models.auth import User

router = APIRouter(prefix="/sensors", tags=["Edge Ingestion & Sensors"])


@router.post(
    "/ingest",
    status_code=status.HTTP_200_OK,
    summary="Ingest Edge Sensor / Hardware Event"
)
def ingest_sensor_event(
    event: ESP32SensorIngestRequest,
    db: Session = Depends(get_db),
    api_key: str = Depends(verify_sensor_api_key),
):
    """
    Ingest a real-time event from edge hardware or ToF sensor.
    """
    return sensor_service.process_esp32_ingest(db, event)


@router.post(
    "/simulate",
    status_code=status.HTTP_200_OK,
    summary="Ingest Simulated Hardware Event"
)
def simulate_sensor_event(
    event: ESP32SensorIngestRequest,
    db: Session = Depends(get_db),
    admin_user: User = Depends(require_admin),
):
    event.is_simulated = True
    return sensor_service.process_esp32_ingest(db, event)


@router.get(
    "/status",
    response_model=HardwareStatusListResponse,
    summary="Sensor Connectivity Status"
)
def get_sensor_status():
    return sensor_service.get_status()
