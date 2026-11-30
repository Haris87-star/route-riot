"""
Route Riot - End-to-End Integration & Failure Resilience Test Suite
Tests:
- End-to-end verification: YOLO reading dispatched to POST /occupancy is verified through GET /bus-status
- Duplicate request idempotency
- Camera communication client network failure resilience (does not crash inference)
- Camera communication client duplicate message suppression
- Simulated database error handling
"""

import pytest
from datetime import datetime, timezone
from unittest.mock import MagicMock
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.database.session import get_db
from computer_vision.client.api_client import BackendApiClient


def test_yolo_reading_verified_through_bus_status(client):
    """
    CRITICAL REQUIREMENT:
    'Ensure that a successful YOLO reading can be verified through GET /bus-status.'
    """
    # 1. Edge Camera sends occupancy update
    yolo_payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 38,
        "capacity": 50,
        "occupancy_percentage": 76.0,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    post_res = client.post("/occupancy", json=yolo_payload)
    assert post_res.status_code == 200

    # 2. Query GET /bus-status
    get_all_res = client.get("/bus-status")
    assert get_all_res.status_code == 200
    all_buses = get_all_res.json()

    target_bus = next((b for b in all_buses if b["bus_id"] == "RR_BUS_01"), None)
    assert target_bus is not None
    assert target_bus["passenger_count"] == 38
    assert target_bus["occupancy_percentage"] == 76.0
    assert target_bus["occupancy_status"] == "HIGH"
    assert target_bus["source"] == "YOLO_CAMERA"

    # 3. Query GET /bus-status/{bus_id}
    single_res = client.get("/bus-status/RR_BUS_01")
    assert single_res.status_code == 200
    single_data = single_res.json()
    assert single_data["bus_id"] == "RR_BUS_01"
    assert single_data["passenger_count"] == 38
    assert single_data["occupancy_percentage"] == 76.0
    assert single_data["occupancy_status"] == "HIGH"


def test_duplicate_requests_idempotency(client):
    """Sending identical requests repeatedly must be idempotent and not create duplicate rows."""
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 22,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    # Send 3 identical requests
    for _ in range(3):
        res = client.post("/occupancy", json=payload)
        assert res.status_code == 200

    status_res = client.get("/bus-status/RR_BUS_01")
    assert status_res.status_code == 200
    assert status_res.json()["passenger_count"] == 22


def test_camera_client_network_failure_does_not_crash():
    """
    CRITICAL REQUIREMENT:
    'Do not allow failed API requests to crash camera inference.'
    BackendApiClient attempting to communicate with a non-existent port
    must fail gracefully, return False, and not raise an unhandled exception.
    """
    client = BackendApiClient(
        api_url="http://127.0.0.1:59999/occupancy",
        timeout_sec=0.5,
        max_retries=1
    )
    # Transmission must return False and not crash
    success = client.send_occupancy_sync(
        bus_id="RR_BUS_01",
        passenger_count=35,
        capacity=50,
        source="YOLO_CAMERA"
    )
    assert success is False, "Connecting to non-existent backend must safely return False"


def test_camera_client_duplicate_message_suppression():
    """Client duplicate protection must suppress identical back-to-back telemetry."""
    client = BackendApiClient(
        api_url="http://localhost:8000/occupancy",
        heartbeat_interval_sec=10.0
    )
    # First send should be allowed
    assert client.should_send("RR_BUS_01", 30, 50) is True

    # Simulate that we just sent it
    client._last_sent_bus_id = "RR_BUS_01"
    client._last_sent_count = 30
    client._last_sent_capacity = 50
    import time
    client._last_sent_time = time.time()

    # Immediate identical reading must be suppressed
    assert client.should_send("RR_BUS_01", 30, 50) is False

    # But if passenger count changes (e.g. 30 -> 31), must send immediately!
    assert client.should_send("RR_BUS_01", 31, 50) is True


def test_simulated_database_unavailable_error():
    """Simulating an unhandled database exception returns HTTP 500 JSON without crashing process."""
    broken_session = MagicMock()
    broken_session.scalars.side_effect = Exception("OperationalError: database disk image is malformed")
    broken_session.execute.side_effect = Exception("OperationalError: database connection lost")

    def override_broken_db():
        yield broken_session

    app.dependency_overrides[get_db] = override_broken_db
    with TestClient(app, raise_server_exceptions=False) as c:
        res = c.get("/bus-status")
        # Global exception handler returns 500 JSON
        assert res.status_code == 500
        assert "detail" in res.json()

    app.dependency_overrides.clear()
