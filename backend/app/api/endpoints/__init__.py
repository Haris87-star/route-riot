from backend.app.api.endpoints.health import router as health_router
from backend.app.api.endpoints.occupancy import router as occupancy_router
from backend.app.api.endpoints.bus_status import router as bus_status_router
from backend.app.api.endpoints.predict import router as predict_router
from backend.app.api.endpoints.routes import router as routes_router
from backend.app.api.endpoints.analytics import router as analytics_router
from backend.app.api.endpoints.sensor import router as sensor_router
from backend.app.api.endpoints.detect import router as detect_router
from backend.app.api.endpoints.stops import router as stops_router
from backend.app.api.endpoints.auth import router as auth_router
from backend.app.api.endpoints.admin_users import router as admin_users_router

__all__ = [
    "health_router",
    "occupancy_router",
    "bus_status_router",
    "predict_router",
    "routes_router",
    "analytics_router",
    "sensor_router",
    "detect_router",
    "stops_router",
    "auth_router",
    "admin_users_router",
]
