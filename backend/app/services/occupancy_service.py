"""
Route Riot - Occupancy Business Service
Handles recalculation, validation, status classification, and latest state retrieval.
"""

import logging
from typing import List, Optional
from datetime import datetime, timezone
from sqlalchemy.orm import Session
from fastapi import HTTPException, status

from backend.app.schemas.occupancy import (
    OccupancyCreateRequest,
    OccupancyUpdateResponse,
    BusStatusResponse,
    OccupancyLevel,
)
from backend.app.repositories.bus_repository import bus_repo

logger = logging.getLogger("route_riot.backend.occupancy")


class OccupancyService:
    @staticmethod
    def classify_status(percentage: float) -> OccupancyLevel:
        """Classify occupancy percentage into standard crowding bands."""
        if percentage < 50.0:
            return OccupancyLevel.LOW
        elif percentage < 75.0:
            return OccupancyLevel.MODERATE
        elif percentage < 95.0:
            return OccupancyLevel.HIGH
        elif percentage <= 100.0:
            return OccupancyLevel.FULL
        else:
            return OccupancyLevel.OVERCROWDED

    def process_occupancy_update(
        self, db: Session, payload: OccupancyCreateRequest
    ) -> OccupancyUpdateResponse:
        """
        Processes POST /occupancy:
        1. Recalculates occupancy percentage strictly on the backend.
        2. Detects discrepancy if client sent an inaccurate percentage.
        3. Assigns semantic crowding classification.
        4. Upserts into latest_occupancy (keeping only the latest operational state).
        """
        # Backend Recalculation
        capacity = max(1, payload.capacity)
        passenger_count = max(0, payload.passenger_count)
        computed_pct = round((passenger_count / capacity) * 100.0, 1)

        # Check client reported value discrepancy
        discrepancy = False
        if payload.occupancy_percentage is not None:
            if abs(payload.occupancy_percentage - computed_pct) > 0.5:
                discrepancy = True
                logger.warning(
                    f"[Occupancy Audit] Discrepancy on {payload.bus_id}: "
                    f"client reported {payload.occupancy_percentage}%, backend computed {computed_pct}%"
                )

        status_level = self.classify_status(computed_pct)
        is_overcrowded = computed_pct > 100.0

        # Persist single latest operational record
        record, is_stale = bus_repo.upsert_latest_occupancy(
            db=db,
            bus_id=payload.bus_id,
            source=payload.source,
            passenger_count=passenger_count,
            capacity=capacity,
            computed_pct=computed_pct,
            reported_pct=payload.occupancy_percentage,
            status=status_level.value,
            timestamp=payload.timestamp or datetime.now(timezone.utc)
        )
        db.commit()

        # Synchronize into live vision memory cache so passenger & admin apps immediately reflect edge CV updates
        try:
            from backend.app.api.endpoints.detect import register_external_occupancy_update
            register_external_occupancy_update(
                bus_id=record.bus_id,
                passenger_count=record.passenger_count,
                capacity=record.capacity,
                computed_pct=record.occupancy_percentage,
                status_str=record.occupancy_status,
                source=record.source,
                timestamp=record.timestamp,
            )
        except Exception as sync_exc:
            logger.debug(f"Live detection cache notice: {sync_exc}")

        if is_stale:
            msg = f"Notice: Incoming reading ({payload.timestamp}) is older than recorded latest state ({record.timestamp}) and was discarded."
            resp_status = "stale_ignored"
        elif is_overcrowded:
            msg = "WARNING: Vehicle is overcrowded (passenger count exceeds legal capacity)!"
            resp_status = "success"
        else:
            msg = "Occupancy updated successfully."
            resp_status = "success"

        return OccupancyUpdateResponse(
            status=resp_status,
            bus_id=record.bus_id,
            passenger_count=record.passenger_count,
            capacity=record.capacity,
            occupancy_percentage=record.occupancy_percentage,
            occupancy_status=OccupancyLevel(record.occupancy_status),
            is_overcrowded=(record.occupancy_percentage > 100.0),
            recalculation_discrepancy=discrepancy,
            source=record.source,
            recorded_at=record.updated_at,
            message=msg
        )

    def get_bus_status(self, db: Session, bus_id: str) -> BusStatusResponse:
        """Retrieves real-time operational status for a single bus."""
        bus = bus_repo.get_by_bus_id(db, bus_id)
        if not bus:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Bus with ID '{bus_id}' not found in active fleet register."
            )

        occ = bus_repo.get_latest_occupancy(db, bus.bus_id)
        count = occ.passenger_count if occ else 0
        cap = occ.capacity if occ else bus.capacity
        pct = occ.occupancy_percentage if occ else 0.0
        occ_status = OccupancyLevel(occ.occupancy_status) if occ else OccupancyLevel.LOW
        source = occ.source if occ else "NOT_REPORTED"
        updated = occ.updated_at if occ else bus.updated_at

        return BusStatusResponse(
            bus_id=bus.bus_id,
            license_plate=bus.license_plate,
            model_name=bus.model_name,
            route_code=bus.route.code if bus.route else None,
            route_name=bus.route.name if bus.route else None,
            capacity=cap,
            passenger_count=count,
            occupancy_percentage=pct,
            occupancy_status=occ_status,
            is_overcrowded=pct > 100.0,
            source=source,
            bus_operational_status=bus.status,
            last_updated=updated
        )

    def list_all_bus_statuses(self, db: Session) -> List[BusStatusResponse]:
        """Returns the latest operational occupancy status for all fleet buses."""
        buses = bus_repo.list_all_buses(db)
        results = []
        for bus in buses:
            occ = bus_repo.get_latest_occupancy(db, bus.bus_id)
            count = occ.passenger_count if occ else 0
            cap = occ.capacity if occ else bus.capacity
            pct = occ.occupancy_percentage if occ else 0.0
            occ_status = OccupancyLevel(occ.occupancy_status) if occ else OccupancyLevel.LOW
            source = occ.source if occ else "NOT_REPORTED"
            updated = occ.updated_at if occ else bus.updated_at

            results.append(
                BusStatusResponse(
                    bus_id=bus.bus_id,
                    license_plate=bus.license_plate,
                    model_name=bus.model_name,
                    route_code=bus.route.code if bus.route else None,
                    route_name=bus.route.name if bus.route else None,
                    capacity=cap,
                    passenger_count=count,
                    occupancy_percentage=pct,
                    occupancy_status=occ_status,
                    is_overcrowded=pct > 100.0,
                    source=source,
                    bus_operational_status=bus.status,
                    last_updated=updated
                )
            )
        return results


occupancy_service = OccupancyService()
