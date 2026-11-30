"""
Route Riot - Operational Analytics Summary Endpoint
GET /analytics/summary
"""

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.schemas.analytics import AnalyticsSummaryResponse
from backend.app.services.analytics_service import analytics_service

router = APIRouter(tags=["Operational Analytics"])


@router.get(
    "/analytics/summary",
    response_model=AnalyticsSummaryResponse,
    summary="Get System-wide Analytics Summary"
)
def get_analytics_summary(db: Session = Depends(get_db)):
    """
    Returns aggregated fleet statistics: average load, crowd category breakdown,
    most/least crowded buses, and active route count.
    """
    return analytics_service.get_summary(db)
