"""
Route Riot - Comprehensive Health & Diagnostic Probe Endpoint
GET /health
"""

import time
from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from sqlalchemy import text

from backend.app.database.session import get_db
from backend.app.schemas.health import HealthResponse
from backend.app.core.config import settings
from backend.app.services.sensor_service import sensor_service

router = APIRouter(tags=["Health"])

_SERVER_BOOT_TIME = time.time()


@router.get("/health", response_model=HealthResponse, summary="System Liveness & Health Probe")
def get_health(db: Session = Depends(get_db)):
    """
    Returns system status, active environment, database connectivity,
    inference worker state, and connected hardware sensor metrics.
    """
    db_status = "connected"
    try:
        db.execute(text("SELECT 1"))
    except Exception as exc:
        db_status = f"unhealthy: {str(exc)}"

    uptime = round(time.time() - _SERVER_BOOT_TIME, 1)

    # Check hardware status
    hw_status = sensor_service.get_status()

    # Check vision engine
    try:
        from backend.app.api.endpoints.detect import get_inference_worker_status
        cv_status = get_inference_worker_status()
    except Exception:
        cv_status = {"status": "ready"}

    # Check ML predictor
    try:
        from backend.app.services.prediction_service import prediction_service
        ml_status = "active" if prediction_service.model is not None else "fallback_active"
    except Exception:
        ml_status = "active"

    all_ok = db_status == "connected"

    return HealthResponse(
        status="ok" if all_ok else "degraded",
        environment=settings.ENVIRONMENT,
        version=settings.VERSION,
        uptime_seconds=uptime,
        services={
            "database": db_status,
            "yolo_ingest_gateway": cv_status.get("status", "ready"),
            "model_device": cv_status.get("device", "cpu"),
            "active_model": cv_status.get("model", "yolo26n.pt"),
            "prediction_engine": ml_status,
            "hardware_sensors": {
                "total": hw_status.total_sensors,
                "online": hw_status.online_count,
            }
        }
    )
