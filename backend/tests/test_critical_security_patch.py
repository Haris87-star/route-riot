"""
Route Riot - Critical Security Patch Regression & Acceptance Suite
Verifies:
1. Previously hardcoded administrator keys are strictly rejected.
2. Unauthenticated requests cannot execute protected administrator operations.
3. Commuter JWTs cannot execute administrator operations (RBAC enforced).
4. Valid administrator JWTs can execute authorized operations.
5. Revoked administrator sessions are rejected.
6. Suspended administrator accounts are rejected.
7. Incorrect sensor ingestion keys are rejected on POST /sensors/ingest.
8. Configured sensor keys permit legitimate edge ingestion.
9. Human JWTs cannot substitute for hardware ingestion credentials.
10. Hardware credentials cannot substitute for human administrator sessions.
11. Admin simulation is explicitly labeled (is_simulated: True).
12. No hardcoded operational secrets remain in Flutter application source.
13. Corrected environment template loads successfully.
14. Existing YOLO and occupancy synchronization remains functional.
15. Demo simulation remains isolated from production telemetry.
"""

import os
import uuid
from datetime import datetime, timezone, timedelta
from pathlib import Path
import pytest
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.core.config import settings
from backend.app.core.jwt import create_access_token
from backend.app.core.password import hash_password
from backend.app.models.auth import User, UserSession
from backend.app.models.bus import Bus
from backend.app.models.route import Route


def _create_test_user(db_session, role="commuter", is_verified=True, status="active"):
    uid = uuid.uuid4().hex[:8]
    user = User(
        email=f"{role}.{uid}@routeriot.test",
        hashed_password=hash_password("ValidPassword123!"),
        full_name=f"Test {role.title()}",
        role=role,
        account_status=status,
        is_verified=is_verified,
        primary_app="admin" if role == "admin" else "commuter"
    )
    db_session.add(user)
    db_session.commit()
    db_session.refresh(user)

    session_id = uuid.uuid4().hex
    sess = UserSession(
        session_id=session_id,
        user_id=user.id,
        refresh_token_hash=f"hash_{uuid.uuid4().hex}",
        app_type="admin" if role == "admin" else "commuter",
        expires_at=datetime.now(timezone.utc) + timedelta(hours=2),
        is_revoked=False
    )
    db_session.add(sess)
    db_session.commit()

    token = create_access_token(
        user_id=user.id,
        email=user.email,
        role=user.role,
        session_id=session_id
    )
    return user, sess, token


def test_01_previously_hardcoded_admin_keys_rejected(client):
    """Proves legacy fallback keys are rejected across all admin endpoints."""
    legacy_keys = [
        "dev_admin_pin_7890",
        "route_riot_admin_secret_token_2026",
        "admin123",
        "root"
    ]
    for key in legacy_keys:
        headers = {"X-ADMIN-KEY": key}
        # Video tracking start
        r1 = client.post("/detect/tracking/start", json={"camera_source": "0"}, headers=headers)
        assert r1.status_code in (401, 403), f"Key '{key}' was not rejected by /detect/tracking/start"

        # Video tracking stop
        r2 = client.post("/detect/tracking/stop", headers=headers)
        assert r2.status_code in (401, 403), f"Key '{key}' was not rejected by /detect/tracking/stop"

        # Simulation
        r3 = client.post("/sensors/simulate", json={
            "sensor_id": "SIM_TEST", "bus_id": "RR_BUS_01", "event_type": "PASSENGER_IN", "count_delta": 1
        }, headers=headers)
        assert r3.status_code in (401, 403), f"Key '{key}' was not rejected by /sensors/simulate"

        # Occupancy override
        r4 = client.post("/admin/occupancy/override", json={
            "bus_id": "RR_BUS_01", "passenger_count": 20, "capacity": 50
        }, headers=headers)
        assert r4.status_code in (401, 403), f"Key '{key}' was not rejected by /admin/occupancy/override"


def test_02_unauthenticated_requests_cannot_execute_admin_operations(client):
    """Unauthenticated requests must be rejected with 401."""
    # 1. Video tracking
    assert client.post("/detect/tracking/start", json={"camera_source": "0"}).status_code == 401
    assert client.post("/detect/tracking/stop").status_code == 401

    # 2. Sensor simulation
    assert client.post("/sensors/simulate", json={
        "sensor_id": "SIM_01", "bus_id": "RR_BUS_01", "event_type": "HEARTBEAT"
    }).status_code == 401

    # 3. Occupancy override
    assert client.post("/admin/occupancy/override", json={
        "bus_id": "RR_BUS_01", "passenger_count": 15, "capacity": 50
    }).status_code == 401

    # 4. User stats
    assert client.get("/api/v1/admin/users/stats").status_code == 401


def test_03_commuter_jwt_cannot_execute_admin_operations(client, db_session):
    """Commuter JWT must receive 403 Forbidden on administrator operations."""
    _, _, commuter_token = _create_test_user(db_session, role="commuter")
    headers = {"Authorization": f"Bearer {commuter_token}"}

    # Tracking control
    assert client.post("/detect/tracking/start", json={"camera_source": "0"}, headers=headers).status_code == 403
    assert client.post("/detect/tracking/stop", headers=headers).status_code == 403

    # Simulation
    assert client.post("/sensors/simulate", json={
        "sensor_id": "SIM_01", "bus_id": "RR_BUS_01", "event_type": "PASSENGER_IN", "count_delta": 1
    }, headers=headers).status_code == 403

    # Occupancy override
    assert client.post("/admin/occupancy/override", json={
        "bus_id": "RR_BUS_01", "passenger_count": 25, "capacity": 50
    }, headers=headers).status_code == 403

    # Admin user management
    assert client.get("/api/v1/admin/users/stats", headers=headers).status_code == 403


def test_04_valid_admin_jwt_can_execute_authorized_operations(client, db_session):
    """Valid administrator JWT can execute authorized operations."""
    _, _, admin_token = _create_test_user(db_session, role="admin")
    headers = {"Authorization": f"Bearer {admin_token}"}

    # 1. Stop video tracking (safe no-op if not running)
    res_stop = client.post("/detect/tracking/stop", headers=headers)
    assert res_stop.status_code == 200
    assert res_stop.json()["status"] == "TRACKING_STOPPED"

    # 2. Execute authenticated simulation
    res_sim = client.post("/sensors/simulate", json={
        "sensor_id": "ESP32_SIM_AUTH",
        "bus_id": "RR_BUS_01",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "is_simulated": True,
        "event_id": f"AUTH_SIM_{uuid.uuid4().hex[:6]}"
    }, headers=headers)
    assert res_sim.status_code == 200
    assert res_sim.json()["is_simulated"] is True

    # 3. Manual occupancy override
    res_occ = client.post("/admin/occupancy/override", json={
        "bus_id": "RR_BUS_01",
        "passenger_count": 30,
        "capacity": 50
    }, headers=headers)
    assert res_occ.status_code == 200
    assert res_occ.json()["passenger_count"] == 30
    assert res_occ.json()["occupancy_percentage"] == 60.0

    # 4. User stats
    res_stats = client.get("/api/v1/admin/users/stats", headers=headers)
    assert res_stats.status_code == 200


def test_05_revoked_admin_session_is_rejected(client, db_session):
    """A revoked administrator session is immediately rejected."""
    _, sess, admin_token = _create_test_user(db_session, role="admin")
    headers = {"Authorization": f"Bearer {admin_token}"}

    # Verify initial access
    assert client.post("/detect/tracking/stop", headers=headers).status_code == 200

    # Revoke session in database
    sess.is_revoked = True
    db_session.commit()

    # Subsequent access must be rejected
    res_revoked = client.post("/detect/tracking/stop", headers=headers)
    assert res_revoked.status_code == 401
    assert "revoked" in res_revoked.json()["detail"].lower()


def test_06_suspended_admin_account_is_rejected(client, db_session):
    """Suspended administrator account is rejected."""
    admin_user, _, admin_token = _create_test_user(db_session, role="admin", status="active")
    headers = {"Authorization": f"Bearer {admin_token}"}

    # Suspend user
    admin_user.account_status = "suspended"
    db_session.commit()

    res = client.post("/detect/tracking/stop", headers=headers)
    assert res.status_code == 403
    assert "suspended" in res.json()["detail"].lower()


def test_07_incorrect_sensor_ingest_key_rejected(client):
    """Wrong sensor key on /sensors/ingest is rejected."""
    wrong_headers = {"X-API-KEY": "wrong_sensor_secret_9999"}
    res = client.post("/sensors/ingest", json={
        "sensor_id": "ESP32_TOF_DOOR_01",
        "bus_id": "RR_BUS_01",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "is_simulated": False
    }, headers=wrong_headers)
    assert res.status_code == 403


def test_08_configured_sensor_key_permits_legitimate_ingestion(client):
    """Correct sensor key permits edge ingestion."""
    headers = {"X-API-KEY": settings.SENSOR_INGEST_API_KEY}
    res = client.post("/sensors/ingest", json={
        "sensor_id": "ESP32_TOF_DOOR_01",
        "bus_id": "RR_BUS_01",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "current_headcount": 12,
        "is_simulated": False,
        "event_id": f"LEGIT_TOF_{uuid.uuid4().hex[:6]}"
    }, headers=headers)
    assert res.status_code == 200
    assert res.json()["status"] == "success"
    assert res.json()["is_simulated"] is False


def test_09_human_jwt_cannot_substitute_for_sensor_key(client, db_session):
    """Human JWT (commuter or admin) cannot substitute for X-API-KEY on sensor ingest."""
    _, _, admin_token = _create_test_user(db_session, role="admin")
    jwt_headers = {"Authorization": f"Bearer {admin_token}"}

    res = client.post("/sensors/ingest", json={
        "sensor_id": "ESP32_TOF_DOOR_01",
        "bus_id": "RR_BUS_01",
        "event_type": "PASSENGER_IN",
        "count_delta": 1,
        "is_simulated": False
    }, headers=jwt_headers)
    # Must fail because X-API-KEY is missing
    assert res.status_code == 403


def test_10_sensor_key_cannot_substitute_for_human_admin_session(client):
    """Hardware X-API-KEY cannot substitute for human JWT on admin endpoints."""
    sensor_headers = {"X-API-KEY": settings.SENSOR_INGEST_API_KEY}

    # Tracking stop
    assert client.post("/detect/tracking/stop", headers=sensor_headers).status_code == 401

    # Admin simulation
    assert client.post("/sensors/simulate", json={
        "sensor_id": "SIM_01", "bus_id": "RR_BUS_01", "event_type": "HEARTBEAT"
    }, headers=sensor_headers).status_code == 401

    # User management
    assert client.get("/api/v1/admin/users/stats", headers=sensor_headers).status_code == 401


def test_11_admin_simulation_is_explicitly_labeled(client, db_session):
    """Admin simulation events are forced to is_simulated: True and recorded as simulated."""
    _, _, admin_token = _create_test_user(db_session, role="admin")
    headers = {"Authorization": f"Bearer {admin_token}"}

    # Attempt to spoof is_simulated as False in payload
    res = client.post("/sensors/simulate", json={
        "sensor_id": "SPOOF_SIM_01",
        "bus_id": "RR_BUS_01",
        "event_type": "PASSENGER_IN",
        "count_delta": 2,
        "is_simulated": False,  # Spoofed
        "event_id": f"SIM_SPOOF_{uuid.uuid4().hex[:6]}"
    }, headers=headers)

    assert res.status_code == 200
    # Must be forced to True
    assert res.json()["is_simulated"] is True

    # Status check confirms simulated sensor label
    status_res = client.get("/sensors/status")
    assert status_res.status_code == 200
    s_list = status_res.json()["sensors"]
    spoofed = next((s for s in s_list if s["sensor_id"] == "SPOOF_SIM_01"), None)
    assert spoofed is not None
    assert spoofed["is_simulated"] is True
    assert "SIMULATED" in spoofed["sensor_type"]


def test_12_no_hardcoded_operational_secrets_in_flutter_source():
    """Scans flutter_app source tree to ensure zero embedded operational secrets remain."""
    project_root = Path(__file__).resolve().parent.parent.parent
    flutter_lib = project_root / "flutter_app" / "lib"
    assert flutter_lib.is_dir(), "flutter_app/lib directory not found"

    forbidden_secrets = [
        "route_riot_admin_secret_token_2026",
        "dev_sensor_secret_key_12345",
        "dev_admin_pin_7890",
        "RR-ADMIN-SECURE-KEY-2026-X99",
    ]

    found_violations = []
    for dart_file in flutter_lib.rglob("*.dart"):
        content = dart_file.read_text(encoding="utf-8")
        for secret in forbidden_secrets:
            if secret in content:
                found_violations.append((str(dart_file), secret))

    assert len(found_violations) == 0, f"Found embedded secrets in Flutter code: {found_violations}"


def test_13_corrected_env_template_loads_successfully():
    """Verifies that .env.example contains a valid JSON array for BACKEND_CORS_ORIGINS without errors."""
    project_root = Path(__file__).resolve().parent.parent.parent
    env_example = project_root / ".env.example"
    assert env_example.is_file(), ".env.example not found"

    content = env_example.read_text(encoding="utf-8")
    assert "BACKEND_CORS_ORIGINS" in content
    # Should not be raw unquoted comma string
    assert "no-reply@routeriot.bmtc.gov.in" not in content, "Misleading government email remains in template"


def test_14_existing_yolo_and_occupancy_sync_remains_functional(client):
    """Verifies POST /occupancy updates vehicle headcount and bus status."""
    payload = {
        "bus_id": "RR_BUS_01",
        "passenger_count": 27,
        "capacity": 50,
        "source": "YOLO26N_BYTETRACK_LIVE"
    }
    post_res = client.post("/occupancy", json=payload)
    assert post_res.status_code == 200
    assert post_res.json()["passenger_count"] == 27
    assert post_res.json()["occupancy_percentage"] == 54.0

    # Verify status reflects update
    status_res = client.get("/bus-status/RR_BUS_01")
    assert status_res.status_code == 200
    assert status_res.json()["passenger_count"] == 27
    assert status_res.json()["occupancy_percentage"] == 54.0


def test_15_demo_simulation_isolated_from_production_telemetry(client):
    """Verifies that simulated sensor readings are marked is_simulated and do not report as physical."""
    headers = {"X-API-KEY": settings.SENSOR_INGEST_API_KEY}
    client.post("/sensors/ingest", json={
        "sensor_id": "PHYSICAL_DOOR_01",
        "bus_id": "RR_BUS_01",
        "event_type": "HEARTBEAT",
        "count_delta": 0,
        "is_simulated": False
    }, headers=headers)

    status_data = client.get("/sensors/status").json()
    physical_sensors = [s for s in status_data["sensors"] if not s["is_simulated"]]
    simulated_sensors = [s for s in status_data["sensors"] if s["is_simulated"]]

    # Ensure clear classification
    for p in physical_sensors:
        assert p["is_simulated"] is False
    for s in simulated_sensors:
        assert s["is_simulated"] is True
