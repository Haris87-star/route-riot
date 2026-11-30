"""
Route Riot - Input Validation & Error Handling Test Suite
Tests:
- Invalid JSON
- Missing required fields
- Negative passenger counts
- Zero / negative capacities
- Empty bus identifiers
"""

import pytest


def test_invalid_json_body(client):
    """Submitting malformed or non-JSON payload returns 422 Unprocessable Entity."""
    response = client.post(
        "/occupancy",
        content="THIS IS NOT VALID JSON {{{{",
        headers={"Content-Type": "application/json"}
    )
    assert response.status_code == 422


def test_missing_required_fields_occupancy(client):
    """Missing bus_id or passenger_count returns 422."""
    # Missing bus_id
    res1 = client.post("/occupancy", json={"passenger_count": 20, "capacity": 50})
    assert res1.status_code == 422

    # Missing passenger_count
    res2 = client.post("/occupancy", json={"bus_id": "RR_BUS_01", "capacity": 50})
    assert res2.status_code == 422

    # Missing capacity
    res3 = client.post("/occupancy", json={"bus_id": "RR_BUS_01", "passenger_count": 20})
    assert res3.status_code == 422


def test_negative_passenger_count_rejected(client):
    """Negative headcount violates ge=0 constraint and must be rejected."""
    payload = {
        "bus_id": "RR_BUS_01",
        "passenger_count": -5,
        "capacity": 50
    }
    response = client.post("/occupancy", json=payload)
    assert response.status_code == 422


def test_zero_or_negative_capacity_rejected(client):
    """Zero or negative capacity violates gt=0 constraint."""
    # Zero capacity
    res1 = client.post("/occupancy", json={"bus_id": "RR_BUS_01", "passenger_count": 10, "capacity": 0})
    assert res1.status_code == 422

    # Negative capacity
    res2 = client.post("/occupancy", json={"bus_id": "RR_BUS_01", "passenger_count": 10, "capacity": -50})
    assert res2.status_code == 422


def test_blank_bus_id_rejected(client):
    """Empty string or pure whitespace bus_id is rejected by validator."""
    res = client.post("/occupancy", json={"bus_id": "   ", "passenger_count": 10, "capacity": 50})
    assert res.status_code == 422


def test_missing_sensor_data_fields(client):
    """POST /sensor-data missing required fields returns 422."""
    res = client.post("/sensor-data", json={"bus_id": "RR_BUS_01"})
    assert res.status_code == 422
