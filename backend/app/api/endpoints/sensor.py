"""
Route Riot - Hardware Sensor Telemetry Endpoint
POST /sensor-data
Kept strictly separate from YOLO camera streams.
"""

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.sensor import SensorDataRequest, SensorDataResponse
from backend.app.services.sensor_service import sensor_service

router = APIRouter(tags=["Hardware Sensors"])


@router.post(
    "/sensor-data",
    response_model=SensorDataResponse,
    status_code=status.HTTP_200_OK,
    summary="Ingest Physical Sensor Telemetry"
)
def ingest_sensor_data(
    payload: SensorDataRequest,
    db: Session = Depends(get_db)
):
    """
    Ingests readings from physical transit sensors (IR break-beams, ToF depth sensors, ultrasonic gates).
    Validates packet structure without assuming live ESP32 deployment.
    """
    return sensor_service.process_sensor_reading(db, payload)
