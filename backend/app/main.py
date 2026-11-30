"""
Route Riot - FastAPI Core Application Entrypoint
Exposes all required transit occupancy, prediction, route, and sensor endpoints.
"""

import os
import threading
from contextlib import asynccontextmanager
from fastapi import FastAPI, Request, status
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from backend.app.core.config import settings
from backend.app.core.logging import logger
from backend.app.database.session import init_db, SessionLocal
from backend.app.models.bus import Bus
from backend.app.models.route import Route
from backend.app.models.occupancy import LatestOccupancy

from backend.app.api.endpoints import (
    health_router,
    occupancy_router,
    bus_status_router,
    predict_router,
    routes_router,
    analytics_router,
    sensor_router,
    detect_router,
    stops_router,
    auth_router,
    admin_users_router,
)
from backend.app.api.endpoints.stops import load_bengaluru_stops


def seed_defaults_if_empty():
    """Seeds real BMTC route & vehicle registry metadata if empty. Zero fabricated occupancy readings."""
    db = SessionLocal()
    try:
        # Remove any legacy fake SEED_INITIAL occupancy rows so only original live detections appear
        deleted = db.query(LatestOccupancy).filter(LatestOccupancy.source == "SEED_INITIAL").delete()
        if deleted:
            db.commit()
            logger.info(f"Purged {deleted} legacy seeded occupancy rows.")

        if db.query(Route).count() == 0:
            logger.info("Initializing BMTC corridor and bus registry metadata...")
            r1 = Route(
                code="356C",
                name="Majestic to Electronic City (BETL Flyover)",
                description="High-frequency Hosur Road / BETL express arterial",
                start_stop="Kempegowda Bus Station (Majestic)",
                end_stop="Electronic City Phase 1",
                total_stops=16,
                is_active=True
            )
            r2 = Route(
                code="500D",
                name="Hebbal to Central Silk Board (ORR)",
                description="Outer Ring Road IT corridor trunk route",
                start_stop="Hebbal Bus Station",
                end_stop="Central Silk Board",
                total_stops=22,
                is_active=True
            )
            r3 = Route(
                code="335E",
                name="Majestic to Kadugodi (ITPL Express)",
                description="Cross-city Whitefield & ITPL express corridor",
                start_stop="Kempegowda Bus Station (Majestic)",
                end_stop="Kadugodi Bus Station",
                total_stops=18,
                is_active=True
            )
            db.add_all([r1, r2, r3])
            db.flush()

            b1 = Bus(
                bus_id="BMTC_356C_VAJRA",
                license_plate="KA-57-EV-0914",
                model_name="Volvo 9400 B11R Vajra AC",
                capacity=55,
                status="ACTIVE",
                route_id=r1.id
            )
            b2 = Bus(
                bus_id="BMTC_500D_VOLVO",
                license_plate="KA-01-FB-5589",
                model_name="Tata Starbus Ultra AC",
                capacity=50,
                status="ACTIVE",
                route_id=r2.id
            )
            b3 = Bus(
                bus_id="BMTC_335E_ITPL",
                license_plate="KA-01-EQ-4421",
                model_name="Volvo 8400 City Bus",
                capacity=50,
                status="ACTIVE",
                route_id=r3.id
            )
            b4 = Bus(
                bus_id="RR_BUS_01",
                license_plate="KA-01-EQ-9042",
                model_name="Volvo 9400 B11R Vajra AC",
                capacity=50,
                status="ACTIVE",
                route_id=r1.id
            )
            db.add_all([b1, b2, b3, b4])
            db.commit()
            logger.info("BMTC route and vehicle registry initialized (awaiting live sensor/camera data).")
    except Exception as exc:
        db.rollback()
        logger.warning(f"Registry initialization notice: {exc}")
    finally:
        db.close()


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan manager: validates production secrets, sets up DB schemas on boot and pre-warms AI models."""
    logger.info("Booting Route Riot Backend Service...")
    settings.validate_production_secrets()
    init_db()
    seed_defaults_if_empty()
    load_bengaluru_stops()
    try:
        from backend.app.api.endpoints.detect import warmup_vision_engine
        threading.Thread(target=warmup_vision_engine, daemon=True).start()
    except Exception as exc:
        logger.warning(f"Could not spawn vision engine warmup thread: {exc}")
    yield
    logger.info("Route Riot Backend Service shut down cleanly.")


app = FastAPI(
    title=settings.APP_NAME,
    version=settings.VERSION,
    description="Route Riot - Real-Time Public Transit Crowding Telemetry & AI Prediction API",
    openapi_url="/openapi.json",
    docs_url="/docs",
    redoc_url="/redoc",
    lifespan=lifespan,
)

# CORS Middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.BACKEND_CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# Global Exception Handler
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    logger.error(f"Internal error processing {request.method} {request.url.path}: {str(exc)}", exc_info=True)
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "An internal server error occurred while processing the transit request."},
    )


# Mount Endpoints at Root Paths as specified in requirements:
# GET /health
# POST /occupancy
# GET /bus-status, GET /bus-status/{bus_id}
# POST /predict
# GET /routes
# GET /analytics/summary
# POST /sensor-data
app.include_router(health_router)
app.include_router(occupancy_router)
app.include_router(bus_status_router)
app.include_router(predict_router)
app.include_router(routes_router)
app.include_router(analytics_router)
app.include_router(sensor_router)
app.include_router(detect_router)
app.include_router(stops_router)
app.include_router(auth_router)
app.include_router(admin_users_router)

# Also mount under /api/v1 prefix for API versioning compatibility
app.include_router(health_router, prefix=settings.API_V1_STR)
app.include_router(occupancy_router, prefix=settings.API_V1_STR)
app.include_router(bus_status_router, prefix=settings.API_V1_STR)
app.include_router(predict_router, prefix=settings.API_V1_STR)
app.include_router(routes_router, prefix=settings.API_V1_STR)
app.include_router(analytics_router, prefix=settings.API_V1_STR)
app.include_router(sensor_router, prefix=settings.API_V1_STR)
app.include_router(detect_router, prefix=settings.API_V1_STR)
app.include_router(stops_router, prefix=settings.API_V1_STR)
app.include_router(auth_router, prefix=settings.API_V1_STR)
app.include_router(admin_users_router, prefix=settings.API_V1_STR)


# Mount High-Precision Industrial Telemetry & Tactical HUD Workstation
workstation_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "workstation"))
if os.path.exists(workstation_dir):
    app.mount("/hud", StaticFiles(directory=workstation_dir, html=True), name="hud")


@app.get("/", tags=["Root"])
def root():
    return {
        "service": settings.APP_NAME,
        "version": settings.VERSION,
        "docs_url": "/docs",
        "hud_workstation": "/hud",
        "health_check": "/health",
        "bus_status": "/bus-status",
        "routes": "/routes",
        "analytics": "/analytics/summary"
    }
