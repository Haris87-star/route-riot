"""
Route Riot - Backend Test Configuration & Fixtures
Uses an in-memory SQLite database with StaticPool so all test connections share the same memory DB.
"""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from backend.app.main import app
from backend.app.database.session import Base, get_db
from backend.app.models.bus import Bus
from backend.app.models.route import Route
from backend.app.models.occupancy import LatestOccupancy

# In-memory SQLite with StaticPool ensures all sessions access the same in-memory DB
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
    """Provides a fresh database session with tables recreated per test."""
    Base.metadata.create_all(bind=test_engine)
    db = TestingSessionLocal()

    # Seed baseline route and test bus
    r = Route(code="RR_ROUTE_TEST", name="Test Route", total_stops=6)
    db.add(r)
    db.flush()

    b = Bus(bus_id="RR_BUS_01", capacity=50, route_id=r.id, model_name="City Bus 50")
    db.add(b)
    db.commit()

    try:
        yield db
    finally:
        db.close()
        Base.metadata.drop_all(bind=test_engine)


@pytest.fixture(scope="function")
def client(db_session):
    """Provides FastAPI TestClient with database dependency override."""
    def override_get_db():
        try:
            yield db_session
        finally:
            pass

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()
