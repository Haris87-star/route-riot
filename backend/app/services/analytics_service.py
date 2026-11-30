"""
Route Riot - Analytics Business Service for GET /analytics/summary
"""

from datetime import datetime, timezone
from typing import Dict
from sqlalchemy.orm import Session
from backend.app.schemas.analytics import AnalyticsSummaryResponse
from backend.app.schemas.occupancy import OccupancyLevel
from backend.app.repositories.bus_repository import bus_repo
from backend.app.repositories.route_repository import route_repo


class AnalyticsService:
    def get_summary(self, db: Session) -> AnalyticsSummaryResponse:
        buses = bus_repo.list_all_buses(db)
        routes = route_repo.list_routes(db)

        total_buses = len(buses)
        if total_buses == 0:
            return AnalyticsSummaryResponse(
                total_active_buses=0,
                fleet_average_occupancy=0.0,
                system_crowd_level=OccupancyLevel.LOW,
                total_routes=len(routes),
                crowd_breakdown={"LOW": 0, "MODERATE": 0, "HIGH": 0, "FULL": 0, "OVERCROWDED": 0},
                most_crowded_bus=None,
                least_crowded_bus=None,
                generated_at=datetime.now(timezone.utc)
            )

        total_pct = 0.0
        breakdown: Dict[str, int] = {"LOW": 0, "MODERATE": 0, "HIGH": 0, "FULL": 0, "OVERCROWDED": 0}
        highest_bus = None
        highest_pct = -1.0
        lowest_bus = None
        lowest_pct = 9999.0

        for bus in buses:
            occ = bus.latest_occupancy
            pct = occ.occupancy_percentage if occ else 0.0
            stat = occ.occupancy_status if occ else "LOW"
            total_pct += pct

            breakdown[stat] = breakdown.get(stat, 0) + 1

            if pct > highest_pct:
                highest_pct = pct
                highest_bus = f"{bus.bus_id} ({pct:.1f}%)"
            if pct < lowest_pct:
                lowest_pct = pct
                lowest_bus = f"{bus.bus_id} ({pct:.1f}%)"

        avg_pct = round(total_pct / total_buses, 1)
        system_status = (
            OccupancyLevel.LOW if avg_pct < 50.0 else
            OccupancyLevel.MODERATE if avg_pct < 75.0 else
            OccupancyLevel.HIGH if avg_pct < 95.0 else
            OccupancyLevel.FULL
        )

        return AnalyticsSummaryResponse(
            total_active_buses=total_buses,
            fleet_average_occupancy=avg_pct,
            system_crowd_level=system_status,
            total_routes=len(routes),
            crowd_breakdown=breakdown,
            most_crowded_bus=highest_bus,
            least_crowded_bus=lowest_bus,
            generated_at=datetime.now(timezone.utc)
        )


analytics_service = AnalyticsService()
