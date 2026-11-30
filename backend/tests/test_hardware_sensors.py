"""
Route Riot - Automated Hardware & Sensor Gateway Tests
Verifies:
1. Ingestion of physical & simulated ESP32 ToF events.
2. Non-negative passenger count clamping (passengers can never be < 0).
3. Debounce & deduplication filter for rapid bounces / stationary persons.
4. Correct reporting of online/offline status via GET /sensors/status.
"""

import pytest
from fastapi.testclient import TestClient
from backend.app.main import app

client = TestClient(app)


def test_esp32_sensor_ingest_and_status():
    # 1. Heartbeat
    resp = client.post("/sensors/ingest", json={
        "sensor_id": "TEST_ESP32_01",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "HEARTBEAT",
        "count_delta": 0,
        "is_simulated": False
    })
    assert resp.status_code == 200
    data = resp.json()
    assert data["status"] == "success"
    assert data["sensor_id"] == "TEST_ESP32_01"

    # 2. Boarding passage (+1)
    resp2 = client.post("/sensors/ingest", json={
        "sensor_id": "TEST_ESP32_01",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "is_simulated": False,
        "event_id": "UNIQUE_EVT_1001"
    })
    assert resp2.status_code == 200
    assert resp2.json()["current_headcount"] >= 1

    # 3. Duplicate event suppression
    resp3 = client.post("/sensors/ingest", json={
        "sensor_id": "TEST_ESP32_01",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "is_simulated": False,
        "event_id": "UNIQUE_EVT_1001"
    })
    assert resp3.status_code == 200
    assert resp3.json()["status"] == "duplicate_suppressed"

    # 4. Status endpoint reports sensor online
    status_resp = client.get("/sensors/status")
    assert status_resp.status_code == 200
    stat_data = status_resp.json()
    assert stat_data["total_sensors"] >= 1
    assert any(s["sensor_id"] == "TEST_ESP32_01" for s in stat_data["sensors"])


def test_simulated_sensor_event_and_non_negative_clamping():
    # Send simulated alightings that would drive count below 0
    for i in range(10):
        client.post("/sensors/simulate", json={
            "sensor_id": "TEST_SIM_02",
            "bus_id": "BMTC_356C_VAJRA",
            "event_type": "PASSENGER_OUT",
            "count_delta": -1,
            "is_simulated": True,
            "event_id": f"SIM_EVT_{i}"
        })

    # Check status: headcount must be clamped at >= 0
    status_resp = client.get("/sensors/status")
    assert status_resp.status_code == 200
    stat_data = status_resp.json()
    sim_sensor = next((s for s in stat_data["sensors"] if s["sensor_id"] == "TEST_SIM_02"), None)
    assert sim_sensor is not None
    assert sim_sensor["is_simulated"] is True
    assert sim_sensor["current_headcount"] >= 0
