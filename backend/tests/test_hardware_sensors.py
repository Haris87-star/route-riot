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


def test_esp32_sensor_ingest_and_status(client):
    sensor_headers = {"X-API-KEY": "dev_sensor_secret_key_12345"}

    # Unauthorized test (missing API key)
    unauth_resp = client.post("/sensors/ingest", json={
        "sensor_id": "TEST_ESP32_01",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "HEARTBEAT",
        "count_delta": 0,
        "is_simulated": False
    })
    assert unauth_resp.status_code == 403

    # 1. Heartbeat with valid API key
    resp = client.post("/sensors/ingest", json={
        "sensor_id": "TEST_ESP32_01",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "HEARTBEAT",
        "count_delta": 0,
        "is_simulated": False
    }, headers=sensor_headers)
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
    }, headers=sensor_headers)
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
    }, headers=sensor_headers)
    assert resp3.status_code == 200
    assert resp3.json()["status"] == "duplicate_suppressed"

    # 4. Status endpoint reports sensor online
    status_resp = client.get("/sensors/status")
    assert status_resp.status_code == 200
    stat_data = status_resp.json()
    assert stat_data["total_sensors"] >= 1
    assert any(s["sensor_id"] == "TEST_ESP32_01" for s in stat_data["sensors"])


def test_simulated_sensor_event_and_non_negative_clamping(client):
    admin_headers = {"X-ADMIN-KEY": "dev_admin_pin_7890"}

    # Unauthorized test for admin simulation endpoint
    unauth_sim = client.post("/sensors/simulate", json={
        "sensor_id": "TEST_SIM_02",
        "bus_id": "BMTC_356C_VAJRA",
        "event_type": "PASSENGER_OUT",
        "count_delta": -1,
        "is_simulated": True,
        "event_id": "SIM_EVT_UNAUTH"
    })
    assert unauth_sim.status_code == 403

    # Send simulated alightings with valid admin key that would drive count below 0
    for i in range(10):
        client.post("/sensors/simulate", json={
            "sensor_id": "TEST_SIM_02",
            "bus_id": "BMTC_356C_VAJRA",
            "event_type": "PASSENGER_OUT",
            "count_delta": -1,
            "is_simulated": True,
            "event_id": f"SIM_EVT_{i}"
        }, headers=admin_headers)

    # Check status: headcount must be clamped at >= 0
    status_resp = client.get("/sensors/status")
    assert status_resp.status_code == 200
    stat_data = status_resp.json()
    sim_sensor = next((s for s in stat_data["sensors"] if s["sensor_id"] == "TEST_SIM_02"), None)
    assert sim_sensor is not None
    assert sim_sensor["is_simulated"] is True
    assert sim_sensor["current_headcount"] >= 0


def test_fused_sensor_fusion_zero_confidence_division():
    from hardware_future.sensor_adapter import (
        SensorReading,
        TelemetrySource,
        FusedSensorFusionEngine,
    )

    yolo_reading = SensorReading(
        bus_id="BMTC_356C_VAJRA",
        source=TelemetrySource.YOLO_CAMERA,
        passenger_count=30,
        capacity=50,
        confidence=0.0,
    )
    tof_reading = SensorReading(
        bus_id="BMTC_356C_VAJRA",
        source=TelemetrySource.TOF_SENSOR,
        passenger_count=32,
        capacity=50,
        confidence=0.0,
    )

    # Must NOT raise ZeroDivisionError and must return UNAVAILABLE with confidence 0.0
    fused = FusedSensorFusionEngine.fuse(yolo_reading, tof_reading)
    assert fused.source == TelemetrySource.FUSED_SENSOR
    assert fused.confidence == 0.0
    assert fused.is_reliable is False
    assert fused.status == "UNAVAILABLE"
    assert fused.raw_telemetry["zero_confidence_fallback"] is True

    # Test weighted fusion when confidence is present
    yolo_reading.confidence = 0.90
    tof_reading.confidence = 0.30
    yolo_reading.passenger_count = 40
    tof_reading.passenger_count = 10
    fused_weighted = FusedSensorFusionEngine.fuse(yolo_reading, tof_reading)
    # 40 * 0.9 + 10 * 0.3 = 36 + 3 = 39 / 1.2 = 32.5 -> 32 or 33
    assert fused_weighted.passenger_count in (32, 33)
    assert fused_weighted.confidence > 0.90


def test_admin_endpoint_authorization(client):
    """Verifies that all administrative control endpoints reject unauthorized commuter requests."""
    # 1. Video tracking start requires X-ADMIN-KEY
    res_start = client.post("/detect/tracking/start", json={"camera_source": "0"})
    assert res_start.status_code == 403

    # 2. Video tracking stop requires X-ADMIN-KEY
    res_stop = client.post("/detect/tracking/stop")
    assert res_stop.status_code == 403

    # 3. Sensor simulation requires X-ADMIN-KEY
    res_sim = client.post("/sensors/simulate", json={"sensor_id": "SIM_01", "bus_id": "RR_BUS_01", "event_type": "HEARTBEAT"})
    assert res_sim.status_code == 403

    # 4. Valid X-ADMIN-KEY is accepted
    admin_headers = {"X-ADMIN-KEY": "dev_admin_pin_7890"}
    res_stop_auth = client.post("/detect/tracking/stop", headers=admin_headers)
    assert res_stop_auth.status_code == 200
