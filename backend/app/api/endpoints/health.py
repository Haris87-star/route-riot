"""
Route Riot - Health Check Endpoint
GET /health
"""

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from sqlalchemy import text

from backend.app.database.session import get_db
from backend.app.schemas.health import HealthResponse
from backend.app.core.config import settings

router = APIRouter(tags=["Health"])


@router.get("/health", response_model=HealthResponse, summary="System Liveness & Health Probe")
def get_health(db: Session = Depends(get_db)):
    """
    Returns system status, active environment, and database connectivity.
    """
    db_status = "connected"
    try:
        db.execute(text("SELECT 1"))
    except Exception as exc:
        db_status = f"unhealthy: {str(exc)}"

    return HealthResponse(
        status="ok" if db_status == "connected" else "degraded",
        environment=settings.ENVIRONMENT,
        version=settings.VERSION,
        services={
            "database": db_status,
            "yolo_ingest_gateway": "ready",
            "prediction_engine": "active"
        }
    )
