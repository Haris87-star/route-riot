"""
Route Riot - Occupancy Recalculation & Latest State Retention Test Suite
Tests:
- Backend recalculation of occupancy rather than blindly trusting client-supplied value
- Single latest operational state retention (no runaway duplicate row creation)
- Overcrowding and crush load detection
"""

import pytest
from datetime import datetime, timezone
from sqlalchemy import select
from backend.app.models.occupancy import LatestOccupancy


def test_backend_recalculates_occupancy_percentage(client):
    """
    CRITICAL REQUIREMENT:
    Recalculate occupancy on the backend rather than blindly trusting a client-provided percentage.
    If client sends count=35 and capacity=50 with false percentage=10,
    the backend must compute (35/50)*100 = 70.0% and flag discrepancy.
    """
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 35,
        "capacity": 50,
        "occupancy_percentage": 10.0,  # Deliberately bogus client percentage
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 200
    data = response.json()

    # Must be 70.0%, NOT 10.0%
    assert data["occupancy_percentage"] == 70.0
    assert data["occupancy_status"] == "MODERATE"
    assert data["recalculation_discrepancy"] is True


def test_retains_only_latest_operational_state(client, db_session):
    """
    CRITICAL ARCHITECTURAL REQUIREMENT:
    'Keep only the latest operational state by default.'
    'Do not repeatedly store every live detection unless explicitly enabled for testing.'
    Five sequential live readings must update the single row for RR_BUS_01.
    """
    counts = [10, 18, 25, 33, 42]
    for c in counts:
        client.post("/occupancy", json={
            "bus_id": "RR_BUS_01",
            "source": "YOLO_CAMERA",
            "passenger_count": c,
            "capacity": 50,
            "timestamp": datetime.now(timezone.utc).isoformat()
        })

    # Query the latest_occupancy table directly
    stmt = select(LatestOccupancy).where(LatestOccupancy.bus_id == "RR_BUS_01")
    records = list(db_session.scalars(stmt).all())

    # Exactly ONE record must exist!
    assert len(records) == 1, "There must be exactly ONE latest record per bus!"
    assert records[0].passenger_count == 42, "Record must reflect the final reading!"
    assert records[0].occupancy_percentage == 84.0


def test_overcrowding_crush_load_detection(client):
    """Passenger count exceeding legal capacity (>100%) triggers OVERCROWDED classification."""
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 55,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["occupancy_percentage"] == 110.0
    assert data["occupancy_status"] == "OVERCROWDED"
    assert data["is_overcrowded"] is True
    assert "WARNING" in data["message"]
