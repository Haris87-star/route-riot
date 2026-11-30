"""
Route Riot - Hardware Sensor Management & Telemetry Ingestion Service
Decoupled from optical YOLO camera streams.
Provides:
1. Thread-safe sensor device registry and online/offline status tracking.
2. Directional passage processing (boarding vs exiting).
3. Non-negative headcount clamping and capacity ceilings.
4. LRU event deduplication & sensor debouncing (prevents double-counting stationary persons).
5. Transparent labelling of simulated hardware events.
6. Automatic reconciliation with SQLite LatestOccupancy state.
"""

import time
import logging
import threading
from collections import OrderedDict
from datetime import datetime, timezone
from typing import Dict, Any, List, Optional
from sqlalchemy.orm import Session

from backend.app.schemas.sensor import (
    SensorDataRequest,
    SensorDataResponse,
    ESP32SensorIngestRequest,
    SensorStatus,
    HardwareStatusListResponse,
    HardwareEvent,
)
from backend.app.schemas.occupancy import OccupancyCreateRequest, OccupancyLevel
from backend.app.repositories.bus_repository import bus_repo

logger = logging.getLogger("route_riot.backend.hardware_sensors")


class HardwareSensorManager:
    """
    Thread-safe operational manager for physical ESP32 gateways, ToF arrays, and simulated hardware.
    """

    def __init__(self, debounce_window_sec: float = 0.35, max_dedup_cache: int = 1000):
        self._lock = threading.Lock()
        self.debounce_window_sec = debounce_window_sec
        self.max_dedup_cache = max_dedup_cache

        # Registry of known sensors: sensor_id -> dict
        self._sensors: Dict[str, Dict[str, Any]] = {}

        # De-duplication cache: event_id / (sensor_id, event_type, window) -> timestamp
        self._recent_events: OrderedDict[str, float] = OrderedDict()

        # Last passage timestamp per sensor to prevent double-counting stationary persons
        self._last_passage_time: Dict[str, float] = {}

    def _is_duplicate_or_bouncing(self, sensor_id: str, event_id: Optional[str], event_type: str) -> bool:
        """Checks if the event is a network retransmission or rapid sensor bounce."""
        now = time.time()

        # 1. Check unique event_id if provided by edge hardware
        if event_id:
            if event_id in self._recent_events:
                logger.info(f"[Hardware DeDup] Duplicate event_id '{event_id}' ignored from {sensor_id}.")
                return True
            self._recent_events[event_id] = now
            if len(self._recent_events) > self.max_dedup_cache:
                self._recent_events.popitem(last=False)

        # 2. Check physical debounce window on passenger passages (ignore bounces < 350ms)
        if event_type in (HardwareEvent.PASSENGER_IN.value, HardwareEvent.PASSENGER_OUT.value):
            last_t = self._last_passage_time.get(sensor_id, 0.0)
            if (now - last_t) < self.debounce_window_sec:
                logger.debug(f"[Hardware Debounce] Rapid bounce on {sensor_id} ({now - last_t:.3f}s < {self.debounce_window_sec}s). Suppressed.")
                return True
            self._last_passage_time[sensor_id] = now

        return False

    def process_esp32_event(
        self, db: Session, payload: ESP32SensorIngestRequest
    ) -> Dict[str, Any]:
        """
        Processes incoming ESP32 / ToF event (physical or simulated).
        Validates event, updates internal headcount, clamps to legal bounds,
        and synchronizes to SQLite LatestOccupancy state.
        """
        from backend.app.services.occupancy_service import occupancy_service

        sensor_id = payload.sensor_id.strip()
        bus_id = payload.bus_id.strip()
        event_type_str = payload.event_type.value if hasattr(payload.event_type, "value") else str(payload.event_type)
        now_utc = payload.timestamp or datetime.now(timezone.utc)
        now_ts = time.time()

        with self._lock:
            # Check deduplication
            if self._is_duplicate_or_bouncing(sensor_id, payload.event_id, event_type_str):
                current_entry = self._sensors.get(sensor_id, {})
                headcount = current_entry.get("current_headcount", 0)
                return {
                    "status": "duplicate_suppressed",
                    "sensor_id": sensor_id,
                    "bus_id": bus_id,
                    "event_type": event_type_str,
                    "current_headcount": headcount,
                    "message": "Duplicate sensor event suppressed by debounce filter."
                }

            # Retrieve or register sensor state
            if sensor_id not in self._sensors:
                # Inherit existing authoritative occupancy so ESP32 reboot does NOT reset count to zero
                existing_occ = bus_repo.get_latest_occupancy(db, bus_id=bus_id)
                initial_count = existing_occ.passenger_count if existing_occ else 0
                self._sensors[sensor_id] = {
                    "sensor_id": sensor_id,
                    "bus_id": bus_id,
                    "sensor_type": "SIMULATED_TOF" if payload.is_simulated else "DUAL_VL53L0X",
                    "is_simulated": payload.is_simulated,
                    "first_seen": now_utc,
                    "last_seen": now_utc,
                    "total_boardings": 0,
                    "total_alightings": 0,
                    "current_headcount": initial_count,
                    "last_event": None,
                }

            sensor_data = self._sensors[sensor_id]
            sensor_data["last_seen"] = now_utc
            sensor_data["bus_id"] = bus_id
            sensor_data["is_simulated"] = payload.is_simulated

            # Ensure bus exists in database register
            bus_record = bus_repo.ensure_bus_exists(db, bus_id=bus_id)
            capacity = bus_record.capacity if bus_record else 55

            # If hardware reported absolute headcount, use that; otherwise calculate delta
            old_headcount = sensor_data["current_headcount"]
            if payload.current_headcount is not None and event_type_str != HardwareEvent.HEARTBEAT.value:
                new_headcount = payload.current_headcount
            else:
                delta = payload.count_delta
                if event_type_str in (HardwareEvent.PASSENGER_IN.value, "PASSENGER_IN", "BOARDING"):
                    delta = abs(delta) if delta != 0 else 1
                    sensor_data["total_boardings"] += delta
                    new_headcount = old_headcount + delta
                elif event_type_str in (HardwareEvent.PASSENGER_OUT.value, "PASSENGER_OUT", "ALIGHTING"):
                    delta = -abs(delta) if delta != 0 else -1
                    sensor_data["total_alightings"] += abs(delta)
                    new_headcount = old_headcount + delta
                else:
                    # HEARTBEAT probe: preserve existing headcount without modifying
                    new_headcount = old_headcount

            # Clamping rules:
            # 1. Headcount can NEVER be negative.
            new_headcount = max(0, new_headcount)
            # 2. Headcount cannot exceed 150% of vehicle capacity (physical crush limit ceiling)
            max_limit = int(capacity * 1.5)
            new_headcount = min(new_headcount, max_limit)

            sensor_data["current_headcount"] = new_headcount
            sensor_data["last_event"] = {
                "event_type": event_type_str,
                "delta": payload.count_delta,
                "confidence": payload.confidence_score,
                "door_state": payload.door_state,
                "distance_mm": payload.distance_measurement_mm,
                "timestamp": now_utc.isoformat(),
                "is_simulated": payload.is_simulated,
            }

        pct = round((new_headcount / max(1, capacity)) * 100.0, 1)

        # Invariant: Heartbeats are device keepalives and must NEVER overwrite valid camera occupancy!
        # Only actual passage events (IN, OUT, SNAPSHOT) synchronize to LatestOccupancy.
        if event_type_str != HardwareEvent.HEARTBEAT.value:
            source_tag = "SIMULATED_TOF" if payload.is_simulated else "ESP32_TOF_SENSOR"

            occ_req = OccupancyCreateRequest(
                bus_id=bus_id,
                source=source_tag,
                passenger_count=new_headcount,
                capacity=capacity,
                occupancy_percentage=pct,
                timestamp=now_utc,
            )
            try:
                occupancy_service.process_occupancy_update(db, occ_req)
            except Exception as exc:
                logger.warning(f"Error persisting sensor occupancy update: {exc}")

        logger.info(
            f"[Hardware Sensor Event] {sensor_id} ({'SIM' if payload.is_simulated else 'HW'}) on {bus_id} -> "
            f"{event_type_str} | Pax: {new_headcount}/{capacity} ({pct}%) | Conf: {payload.confidence_score}"
        )

        return {
            "status": "success",
            "sensor_id": sensor_id,
            "bus_id": bus_id,
            "event_type": event_type_str,
            "is_simulated": payload.is_simulated,
            "current_headcount": new_headcount,
            "capacity": capacity,
            "occupancy_percentage": pct,
            "occupancy_status": occupancy_service.classify_status(pct).value,
            "recorded_at": now_utc.isoformat(),
            "message": f"Hardware event processed. Pax count: {new_headcount}."
        }

    def process_legacy_reading(self, db: Session, payload: SensorDataRequest) -> SensorDataResponse:
        """Adapter for legacy POST /sensor-data."""
        bus_id = payload.bus_id.strip()
        sensor_id = payload.sensor_id.strip()
        bus_repo.ensure_bus_exists(db, bus_id=bus_id)
        db.commit()

        # Update in registry
        now_utc = payload.timestamp or datetime.now(timezone.utc)
        with self._lock:
            if sensor_id not in self._sensors:
                self._sensors[sensor_id] = {
                    "sensor_id": sensor_id,
                    "bus_id": bus_id,
                    "sensor_type": payload.source_type,
                    "is_simulated": False,
                    "first_seen": now_utc,
                    "last_seen": now_utc,
                    "total_boardings": 0,
                    "total_alightings": 0,
                    "current_headcount": 0,
                    "last_event": None,
                }
            self._sensors[sensor_id]["last_seen"] = now_utc
            self._sensors[sensor_id]["last_event"] = {
                "source_type": payload.source_type,
                "distance": payload.distance_measurement,
                "status": payload.device_status,
                "timestamp": now_utc.isoformat(),
            }

        return SensorDataResponse(
            status="success",
            bus_id=bus_id,
            sensor_id=sensor_id,
            source_type=payload.source_type,
            is_simulated=False,
            acknowledged_at=now_utc,
            message=f"Sensor '{sensor_id}' telemetry recorded."
        )

    def get_hardware_status(self) -> HardwareStatusListResponse:
        """Returns the real-time operational status for all registered physical & simulated sensors."""
        now = time.time()
        now_utc = datetime.now(timezone.utc)
        items: List[SensorStatus] = []
        physical_online_count = 0
        simulated_online_count = 0

        with self._lock:
            for sensor_id, data in self._sensors.items():
                last_seen_dt: datetime = data["last_seen"]
                # Seconds since last seen
                if last_seen_dt.tzinfo is None:
                    last_seen_dt = last_seen_dt.replace(tzinfo=timezone.utc)
                diff_sec = max(0.0, (now_utc - last_seen_dt).total_seconds())

                is_sim = data.get("is_simulated", False)
                if diff_sec <= 15.0:
                    status_str = "SIMULATED_ACTIVE" if is_sim else "ONLINE"
                    if is_sim:
                        simulated_online_count += 1
                    else:
                        physical_online_count += 1
                elif diff_sec <= 60.0:
                    status_str = "STANDBY"
                else:
                    status_str = "OFFLINE"

                items.append(
                    SensorStatus(
                        sensor_id=sensor_id,
                        bus_id=data["bus_id"],
                        sensor_type=data["sensor_type"],
                        status=status_str,
                        is_simulated=is_sim,
                        last_seen=last_seen_dt,
                        seconds_since_last_seen=round(diff_sec, 1),
                        total_boardings=data.get("total_boardings", 0),
                        total_alightings=data.get("total_alightings", 0),
                        current_headcount=data.get("current_headcount", 0),
                        last_event=data.get("last_event"),
                    )
                )

        return HardwareStatusListResponse(
            timestamp=now_utc,
            total_sensors=len(items),
            online_count=physical_online_count + simulated_online_count,
            physical_sensors_online=physical_online_count,
            simulated_sensors_online=simulated_online_count,
            sensors=items,
            reconciliation_policy="CAMERA_PRIMARY_TOF_INCREMENTAL"
        )


hardware_sensor_manager = HardwareSensorManager()


class SensorService:
    def process_sensor_reading(
        self, db: Session, payload: SensorDataRequest
    ) -> SensorDataResponse:
        return hardware_sensor_manager.process_legacy_reading(db, payload)

    def process_esp32_ingest(
        self, db: Session, payload: ESP32SensorIngestRequest
    ) -> Dict[str, Any]:
        return hardware_sensor_manager.process_esp32_event(db, payload)

    def get_status(self) -> HardwareStatusListResponse:
        return hardware_sensor_manager.get_hardware_status()


sensor_service = SensorService()
