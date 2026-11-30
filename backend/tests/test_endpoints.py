"""
Route Riot - Comprehensive API Endpoints Test Suite
Verifies functionality of all 8 core endpoints:
- GET /health
- POST /occupancy
- GET /bus-status
- GET /bus-status/{bus_id}
- POST /predict
- GET /routes
- GET /analytics/summary
- POST /sensor-data
"""

import pytest
from datetime import datetime, timezone


def test_get_health(client):
    """GET /health must return ok status and database connectivity."""
    response = client.get("/health")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] in ("ok", "degraded")
    assert "version" in data
    assert "services" in data
    assert data["services"]["database"] == "connected"


def test_post_occupancy_valid(client):
    """POST /occupancy must accept structured YOLO payload and recalculate percentage."""
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 35,
        "capacity": 50,
        "occupancy_percentage": 70,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "success"
    assert data["bus_id"] == "RR_BUS_01"
    assert data["passenger_count"] == 35
    assert data["capacity"] == 50
    assert data["occupancy_percentage"] == 70.0
    assert data["occupancy_status"] == "MODERATE"
    assert data["is_overcrowded"] is False


def test_get_bus_status_all(client):
    """GET /bus-status must list all fleet buses and their latest operational status."""
    # First post an occupancy
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 25,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    client.post("/occupancy", json=payload)

    response = client.get("/bus-status")
    assert response.status_code == 200
    buses = response.json()
    assert isinstance(buses, list)
    assert len(buses) >= 1

    bus1 = next(b for b in buses if b["bus_id"] == "RR_BUS_01")
    assert bus1["passenger_count"] == 25
    assert bus1["occupancy_percentage"] == 50.0
    assert bus1["occupancy_status"] == "MODERATE"


def test_get_bus_status_single(client):
    """GET /bus-status/{bus_id} returns specific bus details or 404."""
    payload = {
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 48,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
    client.post("/occupancy", json=payload)

    response = client.get("/bus-status/RR_BUS_01")
    assert response.status_code == 200
    data = response.json()
    assert data["bus_id"] == "RR_BUS_01"
    assert data["passenger_count"] == 48
    assert data["occupancy_percentage"] == 96.0
    assert data["occupancy_status"] == "FULL"

    # Non-existent bus returns 404
    missing_response = client.get("/bus-status/NON_EXISTENT_BUS_999")
    assert missing_response.status_code == 404


def test_post_predict(client):
    """POST /predict generates forecasts and commuter advice."""
    payload = {
        "bus_id": "RR_BUS_01",
        "horizon_hours": 4
    }
    response = client.post("/predict", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["bus_id"] == "RR_BUS_01"
    assert "predicted_occupancy_percentage" in data
    assert "recommendation" in data
    assert len(data["hourly_forecast"]) == 4


def test_get_routes(client):
    """GET /routes returns active corridors."""
    response = client.get("/routes")
    assert response.status_code == 200
    routes = response.json()
    assert isinstance(routes, list)
    assert len(routes) >= 1
    assert routes[0]["code"] == "RR_ROUTE_TEST"


def test_get_analytics_summary(client):
    """GET /analytics/summary returns fleet load overview."""
    client.post("/occupancy", json={
        "bus_id": "RR_BUS_01",
        "source": "YOLO_CAMERA",
        "passenger_count": 30,
        "capacity": 50,
        "timestamp": datetime.now(timezone.utc).isoformat()
    })

    response = client.get("/analytics/summary")
    assert response.status_code == 200
    data = response.json()
    assert data["total_active_buses"] >= 1
    assert "fleet_average_occupancy" in data
    assert "crowd_breakdown" in data


def test_post_sensor_data(client):
    """POST /sensor-data validates physical sensor message without ESP32 assumptions."""
    payload = {
        "bus_id": "RR_BUS_01",
        "sensor_id": "IR_DOOR_GATE_A",
        "source_type": "IR_BEAM",
        "distance_measurement": 42.5,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "device_status": "ACTIVE"
    }
    response = client.post("/sensor-data", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "success"
    assert data["sensor_id"] == "IR_DOOR_GATE_A"
    assert data["source_type"] == "IR_BEAM"
