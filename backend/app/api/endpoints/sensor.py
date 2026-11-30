"""
Route Riot - Hardware Sensor Telemetry & ESP32 Integration Endpoints
Provides:
1. POST /sensor-data: Ingests raw sensor readings (backward compatible).
2. POST /sensors/ingest: Ingests ESP32 ToF break-beam / directional passage events.
3. POST /sensors/simulate: Ingests simulated hardware events (explicitly labelled).
4. GET /sensors/status: Live operational state of all registered hardware sensors.
"""

from typing import Dict, Any
from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.sensor import (
    SensorDataRequest,
    SensorDataResponse,
    ESP32SensorIngestRequest,
    HardwareStatusListResponse,
)
from backend.app.services.sensor_service import sensor_service
from backend.app.core.security import verify_sensor_api_key, require_admin
from backend.app.models.auth import User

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
    Validates packet structure and registers sensor status.
    """
    return sensor_service.process_sensor_reading(db, payload)


@router.post(
    "/sensors/ingest",
    status_code=status.HTTP_200_OK,
    summary="Ingest Physical ESP32 / ToF Boarding Event"
)
def ingest_esp32_sensor(
    payload: ESP32SensorIngestRequest,
    db: Session = Depends(get_db),
    api_key: str = Depends(verify_sensor_api_key),
):
    """
    Ingests a real-time event from physical ESP32 ToF gateways (PASSENGER_IN / PASSENGER_OUT).
    Debounces duplicate passages, validates non-negative count, and updates SQLite state.
    """
    return sensor_service.process_esp32_ingest(db, payload)


@router.post(
    "/sensors/simulate",
    status_code=status.HTTP_200_OK,
    summary="Ingest Simulated Hardware Event"
)
def simulate_esp32_sensor(
    payload: ESP32SensorIngestRequest,
    db: Session = Depends(get_db),
    admin_user: User = Depends(require_admin),
):
    """
    Sends a simulated ESP32 sensor event through the exact same processing pipeline.
    The response, database state, and telemetry HUD are explicitly labelled as 'SIMULATED_TOF'.
    Strictly protected by require_admin RBAC (valid JWT admin session required).
    """
    # Force simulated flag for transparency
    payload.is_simulated = True
    return sensor_service.process_esp32_ingest(db, payload)


@router.get(
    "/sensors/status",
    response_model=HardwareStatusListResponse,
    summary="Hardware Connectivity & Sensor Status Probe"
)
def get_hardware_status():
    """
    Returns real-time status of all physical and simulated hardware sensors:
    - Online/Offline classification based on last-seen timestamp
    - Directional passage totals (boardings vs alightings)
    - Reconciled passenger headcount
    """
    return sensor_service.get_status()
