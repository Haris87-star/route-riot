"""
Route Riot - Future Hardware Sensor Ingestion Service for POST /sensor-data
Strictly separated from YOLO camera edge processing.
Does not pretend an ESP32 is connected; purely logs and validates physical sensor packets.
"""

import logging
from datetime import datetime, timezone
from sqlalchemy.orm import Session
from backend.app.schemas.sensor import SensorDataRequest, SensorDataResponse
from backend.app.repositories.bus_repository import bus_repo

logger = logging.getLogger("route_riot.backend.sensor")


class SensorService:
    def process_sensor_reading(
        self, db: Session, payload: SensorDataRequest
    ) -> SensorDataResponse:
        """
        Validates hardware sensor packet and acknowledges telemetry.
        """
        # Ensure bus exists in register
        bus_repo.ensure_bus_exists(db, bus_id=payload.bus_id)
        db.commit()

        logger.info(
            f"[Hardware Sensor Ingest] Received packet from Sensor '{payload.sensor_id}' "
            f"on Bus '{payload.bus_id}' | Source: {payload.source_type} | "
            f"Distance: {payload.distance_measurement} | Status: {payload.device_status}"
        )

        return SensorDataResponse(
            status="success",
            bus_id=payload.bus_id,
            sensor_id=payload.sensor_id,
            source_type=payload.source_type,
            acknowledged_at=datetime.now(timezone.utc),
            message=f"Sensor '{payload.sensor_id}' reading successfully validated and logged."
        )


sensor_service = SensorService()
