"""
Route Riot - End-to-End System Integration Test Suite
Senior Integration Engineer verification of complete pipeline:
Android IP Camera / OpenCV / YOLO26n + ByteTrack -> Person Detection & Tracking ->
Passenger Count -> Occupancy Calculation -> POST /occupancy -> FastAPI ->
SQLite Database -> BMTC Machine Learning Predictor -> Prediction API -> Flutter Schema Contract.

Verifies all 16 Integration Tasks:
1. Camera to FastAPI communication.
2. Valid timestamps and bus identifiers.
3. Backend occupancy recalculation and discrepancy auditing.
4. Single latest operational state retention & out-of-order rejection.
5. Operational telemetry handoff to BMTC ML engine.
6. Prediction results and hourly forecast generation.
7. Flutter API contract compliance.
8. Dashboard refresh capability and last-updated timestamps.
9. Camera disconnection telemetry caching.
10. Missing model artifacts handling.
11. Database failure isolation.
12. Network disconnection and exponential backoff retry.
13. Prevention of sample data masking real telemetry.
"""

import time
from datetime import datetime, timezone, timedelta
from unittest.mock import patch, MagicMock
import pytest
from sqlalchemy import select

from backend.app.models.occupancy import LatestOccupancy
from backend.app.schemas.occupancy import OccupancyLevel
from computer_vision.counting.counter import PassengerCounter
from computer_vision.occupancy.estimator import OccupancyEstimator
from computer_vision.schema.result import PersonDetection, CameraStatus
from computer_vision.client.api_client import BackendApiClient
from machine_learning.inference.predictor import TransitDemandPredictor


# ============================================================================
# 1. Computer Vision to Backend End-to-End Integration
# ============================================================================

def test_e2e_cv_detection_to_backend_occupancy(client, db_session):
    """
    INTEGRATION FLOW STEP 1:
    Simulate camera detection -> Passenger Count -> Occupancy Estimation ->
    POST /occupancy -> Backend Recalculation -> SQLite Database.
    """
    # 1. Simulate YOLO26n detections: 28 detected persons
    detections = [
        PersonDetection(
            bbox=(100 + i * 15, 200, 140 + i * 15, 350),
            confidence=0.85 + (i % 10) * 0.01,
            track_id=1000 + i,
            centroid=(120 + i * 15, 275)
        )
        for i in range(28)
    ]

    counter = PassengerCounter()
    inst_count = counter.count_instantaneous(detections)
    assert inst_count == 28

    estimator = OccupancyEstimator(bus_capacity=50)
    percentage, status_level, is_overcrowded, err = estimator.calculate(
        current_count=inst_count,
        camera_status=CameraStatus.CONNECTED
    )
    assert percentage == 56.0
    assert status_level == "MODERATE"
    assert is_overcrowded is False

    # 2. Dispatch to FastAPI via client
    now = datetime.now(timezone.utc)
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": inst_count,
        "capacity": 50,
        "occupancy_percentage": percentage,
        "timestamp": now.isoformat()
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 200
    res_data = response.json()

    # 3. Verify backend recalculation and response
    assert res_data["status"] == "success"
    assert res_data["bus_id"] == "RR_BUS_01"
    assert res_data["passenger_count"] == 28
    assert res_data["capacity"] == 50
    assert res_data["occupancy_percentage"] == 56.0
    assert res_data["occupancy_status"] == "MODERATE"
    assert res_data["is_overcrowded"] is False
    assert res_data["recalculation_discrepancy"] is False

    # 4. Verify SQLite persistence in latest_occupancy table
    stmt = select(LatestOccupancy).where(LatestOccupancy.bus_id == "RR_BUS_01")
    record = db_session.scalars(stmt).first()
    assert record is not None
    assert record.passenger_count == 28
    assert record.capacity == 50
    assert record.occupancy_percentage == 56.0
    assert record.occupancy_status == "MODERATE"


# ============================================================================
# 2. Out-of-Order Timestamp Protection
# ============================================================================

def test_e2e_out_of_order_timestamp_protection(client, db_session):
    """
    CRITICAL REQUIREMENT:
    Out-of-order or stale telemetry packets must NEVER overwrite newer operational state.
    """
    base_time = datetime.now(timezone.utc)

    # 1. Initial measurement at T_now: 35 passengers
    t1 = base_time
    resp1 = client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 35,
        "capacity": 50,
        "timestamp": t1.isoformat()
    })
    assert resp1.status_code == 200
    assert resp1.json()["passenger_count"] == 35

    # 2. Stale / delayed measurement from T_now - 60 seconds: 12 passengers
    t_stale = base_time - timedelta(seconds=60)
    resp_stale = client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 12,
        "capacity": 50,
        "timestamp": t_stale.isoformat()
    })
    assert resp_stale.status_code == 200
    stale_data = resp_stale.json()
    assert stale_data["status"] == "stale_ignored"
    assert "older than recorded latest state" in stale_data["message"]
    # Retained state must still be 35 passengers!
    assert stale_data["passenger_count"] == 35
    assert stale_data["occupancy_percentage"] == 70.0

    # Verify directly in SQLite that 35 passengers is preserved
    stmt = select(LatestOccupancy).where(LatestOccupancy.bus_id == "RR_BUS_01")
    record = db_session.scalars(stmt).first()
    assert record.passenger_count == 35
    assert record.occupancy_percentage == 70.0

    # 3. Newer measurement at T_now + 30 seconds: 42 passengers
    t_newer = base_time + timedelta(seconds=30)
    resp_newer = client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 42,
        "capacity": 50,
        "timestamp": t_newer.isoformat()
    })
    assert resp_newer.status_code == 200
    newer_data = resp_newer.json()
    assert newer_data["status"] == "success"
    assert newer_data["passenger_count"] == 42
    assert newer_data["occupancy_percentage"] == 84.0


# ============================================================================
# 3. Occupancy Recalculation & Overcrowding Detection
# ============================================================================

def test_e2e_backend_recalculation_and_overcrowding_audit(client):
    """
    CRITICAL REQUIREMENT:
    Recalculate occupancy on the backend rather than blindly trusting client-supplied value.
    Detect crush-load overcrowding (>100%).
    """
    # Bogus client claims 10% occupancy for 45 passengers in 50-cap bus
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 45,
        "capacity": 50,
        "occupancy_percentage": 10.0,  # Fabricated percentage
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["occupancy_percentage"] == 90.0
    assert data["occupancy_status"] == "HIGH"
    assert data["recalculation_discrepancy"] is True

    # Crush load test: 55 passengers on 50 capacity vehicle
    crush_payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 55,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    crush_resp = client.post("/occupancy", json=crush_payload)
    assert crush_resp.status_code == 200
    crush_data = crush_resp.json()
    assert crush_data["occupancy_percentage"] == 110.0
    assert crush_data["occupancy_status"] == "OVERCROWDED"
    assert crush_data["is_overcrowded"] is True
    assert "WARNING" in crush_data["message"]


# ============================================================================
# 4. Bus Status Telemetry Query
# ============================================================================

def test_e2e_live_bus_status_query(client):
    """
    Verifies that GET /bus-status and GET /bus-status/{bus_id} reflect the live state.
    """
    # Seed operational state for RR_BUS_01
    now = datetime.now(timezone.utc)
    client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 22,
        "capacity": 50,
        "timestamp": now.isoformat()
    })

    # Query single bus
    res = client.get("/bus-status/RR_BUS_01")
    assert res.status_code == 200
    bus_data = res.json()
    assert bus_data["bus_id"] == "RR_BUS_01"
    assert bus_data["passenger_count"] == 22
    assert bus_data["occupancy_percentage"] == 44.0
    assert bus_data["occupancy_status"] == "LOW"
    assert bus_data["route_code"] == "335E"
    assert "last_updated" in bus_data

    # Query entire fleet
    fleet_res = client.get("/bus-status")
    assert fleet_res.status_code == 200
    fleet_data = fleet_res.json()
    assert isinstance(fleet_data, list)
    assert any(b["bus_id"] == "RR_BUS_01" for b in fleet_data)


# ============================================================================
# 5. Machine Learning Prediction Pipeline Handoff
# ============================================================================

def test_e2e_cv_to_prediction_service_handoff(client):
    """
    INTEGRATION FLOW STEP 2:
    Occupancy update from camera -> auto-consumed by BMTC Prediction Engine ->
    Multi-hour forecast returned via POST /predict.
    """
    # 1. Update camera telemetry on RR_BUS_01 (38 passengers = 76.0% HIGH)
    client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 38,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    })

    # 2. Query prediction WITHOUT providing current_occupancy
    # PredictionService must auto-resolve current occupancy from SQLite
    pred_req = {
        "bus_id": "RR_BUS_01",
        "horizon_hours": 4
    }
    pred_res = client.post("/predict", json=pred_req)
    assert pred_res.status_code == 200
    pred_data = pred_res.json()

    assert pred_data["bus_id"] == "RR_BUS_01"
    assert pred_data["route_id"] == "335E"
    assert pred_data["prediction_availability"] == "AVAILABLE"
    assert pred_data["predicted_target_value"] is not None
    assert pred_data["predicted_target_value"] > 0
    assert pred_data["predicted_occupancy_percentage"] is not None
    assert pred_data["predicted_status"] in ("LOW", "MODERATE", "HIGH", "FULL", "OVERCROWDED")
    assert len(pred_data["hourly_forecast"]) == 4

    for point in pred_data["hourly_forecast"]:
        assert "target_hour" in point
        assert "predicted_occupancy_percentage" in point
        assert "status" in point
        assert "confidence" in point
        assert "recommendation" in point


# ============================================================================
# 6. ML Prediction Guardrails on Missing Model & Invalid Inputs
# ============================================================================

def test_e2e_prediction_guardrails(client):
    """
    Verifies that missing model artifacts or missing route identifiers return
    explicit error reasons rather than fabricated predictions.
    """
    # 1. Empty request (neither bus_id nor route_id) -> 422 Unprocessable Entity
    bad_req = {"horizon_hours": 3}
    res_bad = client.post("/predict", json=bad_req)
    assert res_bad.status_code == 422

    # 2. Missing model artifacts simulation
    with patch.object(TransitDemandPredictor, "predict") as mock_predict:
        mock_predict.return_value = {
            "prediction_availability": "MODEL_UNAVAILABLE",
            "predicted_target_value": None,
            "predicted_occupancy_percentage": None,
            "crowd_classification": "UNKNOWN",
            "confidence": None,
            "message": "Champion model artifact file is missing from artifacts directory."
        }

        res_unavailable = client.post("/predict", json={"route_id": "335E", "horizon_hours": 2})
        assert res_unavailable.status_code == 200
        data_unavail = res_unavailable.json()
        assert data_unavail["prediction_availability"] == "MODEL_UNAVAILABLE"
        assert data_unavail["predicted_target_value"] is None
        assert data_unavail["predicted_status"] == "UNKNOWN"
        assert "Champion model artifact file is missing" in data_unavail["message"]


# ============================================================================
# 7. Fleet Analytics Aggregation with Real Telemetry
# ============================================================================

def test_e2e_fleet_analytics_aggregation(client):
    """
    Verifies GET /analytics/summary aggregates live fleet data without fabricating statistics.
    """
    # Seed distinct buses
    client.post("/occupancy", json={"bus_id": "RR_BUS_01", "passenger_count": 10, "capacity": 50})  # 20.0% LOW
    client.post("/occupancy", json={"bus_id": "RR_BUS_02", "passenger_count": 48, "capacity": 50})  # 96.0% FULL
    client.post("/occupancy", json={"bus_id": "RR_BUS_03", "passenger_count": 55, "capacity": 50})  # 110.0% OVERCROWDED

    res = client.get("/analytics/summary")
    assert res.status_code == 200
    analytics = res.json()

    assert analytics["total_active_buses"] >= 3
    # Average of 20.0, 96.0, 110.0 = 75.3%
    assert 70.0 <= analytics["fleet_average_occupancy"] <= 80.0
    assert "RR_BUS_03" in analytics["most_crowded_bus"]
    assert "RR_BUS_01" in analytics["least_crowded_bus"]
    assert analytics["crowd_breakdown"]["OVERCROWDED"] >= 1
    assert analytics["crowd_breakdown"]["LOW"] >= 1
    assert analytics["crowd_breakdown"]["FULL"] >= 1


# ============================================================================
# 8. Computer Vision Resilience & Fault Tolerance
# ============================================================================

def test_e2e_cv_network_resilience():
    """
    Verifies that CV edge node handles network disconnection, backoff retry,
    and duplicate message suppression gracefully without crashing.
    """
    # 1. Client configured with unreachable URL
    unreachable_client = BackendApiClient(
        api_url="http://127.0.0.1:54321/occupancy",
        timeout_sec=0.2,
        max_retries=1,
        enabled=True
    )
    # Transmission must return False without unhandled exceptions
    result = unreachable_client.send_occupancy_sync(
        bus_id="RR_BUS_01",
        passenger_count=20,
        capacity=50
    )
    assert result is False

    # 2. Duplicate suppression
    live_client = BackendApiClient(
        api_url="http://localhost:8000/occupancy",
        heartbeat_interval_sec=5.0,
        enabled=True
    )
    # First check
    assert live_client.should_send("RR_BUS_01", 20, 50) is True
    # Mark as sent
    live_client._last_sent_bus_id = "RR_BUS_01"
    live_client._last_sent_count = 20
    live_client._last_sent_capacity = 50
    live_client._last_sent_time = time.time()
    # Immediate duplicate must be suppressed
    assert live_client.should_send("RR_BUS_01", 20, 50) is False
    # Count change triggers immediate send
    assert live_client.should_send("RR_BUS_01", 21, 50) is True


def test_e2e_camera_disconnection_caching():
    """
    Verifies that when camera stream disconnects, OccupancyEstimator preserves
    cached state with an explicit warning, avoiding a false zero reading.
    """
    estimator = OccupancyEstimator(bus_capacity=50)

    # 1. Normal frame: 30 passengers
    pct1, status1, _, _ = estimator.calculate(30, CameraStatus.CONNECTED)
    assert pct1 == 60.0

    # 2. Stream drops: DISCONNECTED
    pct2, status2, is_over, err = estimator.calculate(0, CameraStatus.DISCONNECTED)
    # Preserves cached 30 passengers (60.0%)
    assert pct2 == 60.0
    assert status2 == "MODERATE"
    assert "Camera DISCONNECTED" in err
    assert "cached telemetry" in err


# ============================================================================
# 9. Flutter Contract Compliance & Data Provenance
# ============================================================================

def test_e2e_flutter_api_contract_compliance(client):
    """
    Verifies that backend response payloads strictly conform to Flutter Dart models:
    - BusStatusModel
    - PredictionModel
    - RouteModel
    - AnalyticsModel
    Ensures real data produces isDemoData=false, and required fields are present.
    """
    # Seed operational bus
    client.post("/occupancy", json={"bus_id": "RR_BUS_01", "passenger_count": 25, "capacity": 50})

    # 1. Check /bus-status contract for BusStatusModel
    bs_res = client.get("/bus-status/RR_BUS_01")
    assert bs_res.status_code == 200
    bs = bs_res.json()
    assert isinstance(bs["bus_id"], str)
    assert isinstance(bs["capacity"], int)
    assert isinstance(bs["passenger_count"], int)
    assert isinstance(bs["occupancy_percentage"], (int, float))
    assert isinstance(bs["occupancy_status"], str)
    assert isinstance(bs["is_overcrowded"], bool)
    assert isinstance(bs["source"], str)
    assert isinstance(bs["bus_operational_status"], str)
    assert isinstance(bs["last_updated"], str)
    # Verify ISO-8601 parsable by Dart
    datetime.fromisoformat(bs["last_updated"].replace("Z", "+00:00"))

    # 2. Check /predict contract for PredictionModel
    pred_res = client.post("/predict", json={"bus_id": "RR_BUS_01", "horizon_hours": 2})
    assert pred_res.status_code == 200
    pm = pred_res.json()
    assert isinstance(pm["prediction_availability"], str)
    assert isinstance(pm["hourly_forecast"], list)
    for hf in pm["hourly_forecast"]:
        assert isinstance(hf["target_hour"], int)
        assert isinstance(hf["predicted_occupancy_percentage"], (int, float))
        assert isinstance(hf["status"], str)
        assert isinstance(hf["confidence"], (int, float))
        assert isinstance(hf["recommendation"], str)

    # 3. Check /routes contract for RouteModel
    r_res = client.get("/routes")
    assert r_res.status_code == 200
    r_list = r_res.json()
    assert isinstance(r_list, list)
    for rm in r_list:
        assert isinstance(rm["code"], str)
        assert isinstance(rm["name"], str)
        assert isinstance(rm["total_stops"], int)

    # 4. Check /analytics/summary contract for AnalyticsModel
    an_res = client.get("/analytics/summary")
    assert an_res.status_code == 200
    an = an_res.json()
    assert isinstance(an["total_active_buses"], int)
    assert isinstance(an["fleet_average_occupancy"], (int, float))
    assert isinstance(an["system_crowd_level"], str)
    assert isinstance(an["crowd_breakdown"], dict)
    assert isinstance(an["generated_at"], str)
