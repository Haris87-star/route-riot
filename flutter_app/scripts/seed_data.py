"""
Route Riot - Database Seeding Script
Initializes sample transit routes, stations, vehicles, and baseline occupancy records.
"""

import sys
import asyncio
from pathlib import Path
from datetime import datetime, timezone

# Ensure project root is in sys.path
root_dir = Path(__file__).parent.parent.resolve()
sys.path.insert(0, str(root_dir))

from backend.app.database.session import AsyncSessionLocal, engine, Base
from backend.app.models.route import Route, Stop, RouteStop
from backend.app.models.vehicle import Vehicle
from backend.app.models.occupancy import OccupancyLog


async def seed():
    print("Starting Route Riot database seeding...")

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    async with AsyncSessionLocal() as session:
        # Check if routes already exist
        from sqlalchemy import select
        res = await session.execute(select(Route))
        if res.scalars().first():
            print("Database already contains route records. Skipping seed.")
            return

        # 1. Create Transit Routes
        route1 = Route(
            code="M104",
            name="Broadway & 42nd Ave Express",
            description="Major north-south arterial bus corridor connecting midtown and university hubs.",
            mode="bus",
            color_hex="#2563EB",
            is_active=True,
        )
        route2 = Route(
            code="RED-LINE",
            name="Central Metro Rapid Rail",
            description="High-frequency subterranean metro corridor connecting the downtown core.",
            mode="train",
            color_hex="#DC2626",
            is_active=True,
        )
        route3 = Route(
            code="B44-SBS",
            name="Nostrand Ave Select Bus Service",
            description="Dedicated bus lane rapid transit service with off-board fare collection.",
            mode="bus",
            color_hex="#059669",
            is_active=True,
        )
        session.add_all([route1, route2, route3])
        await session.flush()

        # 2. Create Stops
        stops = [
            Stop(code="ST-01", name="Downtown Central Station", latitude=40.7128, longitude=-74.0060),
            Stop(code="ST-02", name="Civic Center & City Hall", latitude=40.7135, longitude=-74.0050),
            Stop(code="ST-03", name="University Campus South", latitude=40.7200, longitude=-73.9980),
            Stop(code="ST-04", name="Tech Park Plaza", latitude=40.7300, longitude=-73.9900),
            Stop(code="ST-05", name="Northern Terminal", latitude=40.7400, longitude=-73.9800),
        ]
        session.add_all(stops)
        await session.flush()

        # 3. Associate Stops to Route 1
        for idx, stop in enumerate(stops, start=1):
            session.add(
                RouteStop(
                    route_id=route1.id,
                    stop_id=stop.id,
                    sequence_order=idx,
                    estimated_dwell_seconds=30
                )
            )

        # 4. Create Vehicles
        v1 = Vehicle(
            identifier="BUS-8042",
            capacity_total=60,
            capacity_seated=40,
            capacity_standing=20,
            vehicle_type="standard_bus",
            status="active",
            route_id=route1.id
        )
        v2 = Vehicle(
            identifier="BUS-8043",
            capacity_total=60,
            capacity_seated=40,
            capacity_standing=20,
            vehicle_type="standard_bus",
            status="active",
            route_id=route1.id
        )
        v3 = Vehicle(
            identifier="TRAIN-R04",
            capacity_total=320,
            capacity_seated=180,
            capacity_standing=140,
            vehicle_type="metro_train",
            status="active",
            route_id=route2.id
        )
        session.add_all([v1, v2, v3])
        await session.flush()

        # 5. Add Initial Occupancy Snapshots
        now = datetime.now(timezone.utc)
        session.add_all([
            OccupancyLog(
                vehicle_id=v1.id,
                passenger_count=22,
                capacity_percentage=36.7,
                status="LOW",
                source="camera_cv",
                recorded_at=now
            ),
            OccupancyLog(
                vehicle_id=v2.id,
                passenger_count=51,
                capacity_percentage=85.0,
                status="HIGH",
                source="camera_cv",
                recorded_at=now
            ),
            OccupancyLog(
                vehicle_id=v3.id,
                passenger_count=295,
                capacity_percentage=92.2,
                status="HIGH",
                source="sensor_apc",
                recorded_at=now
            ),
        ])

        await session.commit()
        print("Database successfully seeded with transit routes, stations, fleet, and occupancy data!")


if __name__ == "__main__":
    asyncio.run(seed())
