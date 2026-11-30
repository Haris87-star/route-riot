"""
Route Riot - End-to-End Test Fixtures & Configurations
Configures isolated in-memory SQLite database and FastAPI TestClient with standard routes and buses.
"""

import sys
from pathlib import Path
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

# Ensure route-riot root is on sys.path
root_dir = Path(__file__).parent.parent.resolve()
if str(root_dir) not in sys.path:
    sys.path.insert(0, str(root_dir))

from backend.app.main import app
from backend.app.database.session import Base, get_db
from backend.app.models.bus import Bus
from backend.app.models.route import Route

SQLALCHEMY_TEST_DATABASE_URL = "sqlite:///:memory:"

test_engine = create_engine(
    SQLALCHEMY_TEST_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)

TestingSessionLocal = sessionmaker(
    bind=test_engine,
    autocommit=False,
    autoflush=False,
    expire_on_commit=False,
)


@pytest.fixture(scope="function")
def db_session():
    """Provides a fresh isolated database per test."""
    Base.metadata.create_all(bind=test_engine)
    db = TestingSessionLocal()

    # Seed baseline BMTC corridors and fleet units
    r1 = Route(code="335E", name="Majestic to Kadugodi", total_stops=28)
    r2 = Route(code="500D", name="Hebbal to Central Silk Board", total_stops=34)
    db.add_all([r1, r2])
    db.flush()

    b1 = Bus(bus_id="RR_BUS_01", capacity=50, route_id=r1.id, model_name="Volvo 8400 City")
    b2 = Bus(bus_id="RR_BUS_02", capacity=50, route_id=r2.id, model_name="Tata Marcopolo BS6")
    db.add_all([b1, b2])
    db.commit()

    try:
        yield db
    finally:
        db.close()
        Base.metadata.drop_all(bind=test_engine)


@pytest.fixture(scope="function")
def client(db_session):
    """Provides FastAPI TestClient wired to the test session."""
    def override_get_db():
        try:
            yield db_session
        finally:
            pass

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
