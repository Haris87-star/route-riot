"""
Route Riot - Computer Vision Backend Communication Client
Dispatches real-time occupancy updates to FastAPI POST /occupancy.
Features:
- Configurable API URL (CLI, ENV, or default).
- Non-blocking asynchronous worker thread (never blocks camera inference FPS).
- Duplicate message protection (suppresses identical back-to-back telemetry).
- Automatic retry with exponential backoff.
- Network failure resilience with structured logging.
"""

import time
import json
import logging
import threading
import urllib.request
import urllib.error
from typing import Optional, Dict, Any
from datetime import datetime, timezone

logger = logging.getLogger("route_riot.cv.client")


class BackendApiClient:
    """
    HTTP communication client connecting Computer Vision edge nodes to Route Riot backend.
    """

    def __init__(
        self,
        api_url: str = "http://localhost:8000/occupancy",
        timeout_sec: float = 3.0,
        max_retries: int = 2,
        heartbeat_interval_sec: float = 5.0,
        enabled: bool = True,
    ):
        self.api_url = api_url.rstrip("/")
        # Ensure points to /occupancy
        if not self.api_url.endswith("/occupancy"):
            self.api_url = f"{self.api_url}/occupancy"

        self.timeout_sec = timeout_sec
        self.max_retries = max_retries
        self.heartbeat_interval_sec = heartbeat_interval_sec
        self.enabled = enabled

        # Duplicate protection state
        self._last_sent_bus_id: Optional[str] = None
        self._last_sent_count: Optional[int] = None
        self._last_sent_capacity: Optional[int] = None
        self._last_sent_time: float = 0.0

        # Non-blocking transmission worker
        self._lock = threading.Lock()
        self._active_thread: Optional[threading.Thread] = None

    def should_send(self, bus_id: str, passenger_count: int, capacity: int) -> bool:
        """
        Duplicate message protection logic:
        - Sends immediately if passenger count or bus_id changes.
        - Otherwise, throttles transmissions to heartbeat_interval_sec.
        """
        now = time.time()
        with self._lock:
            if bus_id != self._last_sent_bus_id:
                return True
            if passenger_count != self._last_sent_count:
                return True
            if capacity != self._last_sent_capacity:
                return True
            if now - self._last_sent_time >= self.heartbeat_interval_sec:
                return True
            return False

    def send_occupancy_async(
        self,
        bus_id: str,
        passenger_count: int,
        capacity: int,
        source: str = "YOLO_CAMERA",
        timestamp: Optional[datetime] = None
    ) -> bool:
        """
        Spawns a detached worker thread to transmit occupancy telemetry without stalling
        the video capture or YOLO inference loop.
        """
        if not self.enabled:
            return False

        if not self.should_send(bus_id, passenger_count, capacity):
            return False  # Suppressed by duplicate protection

        # If a previous send worker is still running, avoid queue pile-up
        if self._active_thread is not None and self._active_thread.is_alive():
            return False

        t = threading.Thread(
            target=self._send_worker,
            args=(bus_id, passenger_count, capacity, source, timestamp),
            daemon=True
        )
        self._active_thread = t
        t.start()
        return True

    def send_occupancy_sync(
        self,
        bus_id: str,
        passenger_count: int,
        capacity: int,
        source: str = "YOLO_CAMERA",
        timestamp: Optional[datetime] = None
    ) -> bool:
        """Synchronous version for direct testing and script execution."""
        if not self.enabled:
            return False

        if not self.should_send(bus_id, passenger_count, capacity):
            return False

        return self._transmit(bus_id, passenger_count, capacity, source, timestamp)

    def _send_worker(
        self,
        bus_id: str,
        passenger_count: int,
        capacity: int,
        source: str,
        timestamp: Optional[datetime]
    ):
        """Worker thread entrypoint."""
        try:
            self._transmit(bus_id, passenger_count, capacity, source, timestamp)
        except Exception as exc:
            logger.error(f"[BackendClient] Unexpected transmission worker exception: {exc}")

    def _transmit(
        self,
        bus_id: str,
        passenger_count: int,
        capacity: int,
        source: str,
        timestamp: Optional[datetime]
    ) -> bool:
        """Performs actual HTTP POST with retry logic and error isolation."""
        now = time.time()
        ts_iso = (timestamp or datetime.now(timezone.utc)).isoformat()
        computed_pct = round((passenger_count / max(1, capacity)) * 100.0, 1)

        payload = {
            "bus_id": bus_id,
            "source": source,
            "passenger_count": passenger_count,
            "capacity": capacity,
            "occupancy_percentage": computed_pct,
            "timestamp": ts_iso
        }
        data_bytes = json.dumps(payload).encode("utf-8")

        for attempt in range(1, self.max_retries + 2):
            try:
                req = urllib.request.Request(
                    url=self.api_url,
                    data=data_bytes,
                    headers={
                        "Content-Type": "application/json",
                        "User-Agent": "RouteRiot-CV-Client/1.1"
                    },
                    method="POST"
                )
                with urllib.request.urlopen(req, timeout=self.timeout_sec) as resp:
                    if resp.status in (200, 201):
                        with self._lock:
                            self._last_sent_bus_id = bus_id
                            self._last_sent_count = passenger_count
                            self._last_sent_capacity = capacity
                            self._last_sent_time = now
                        logger.info(
                            f"[BackendClient] Dispatched occupancy to {self.api_url}: "
                            f"{bus_id} -> {passenger_count}/{capacity} ({computed_pct}%) [Status: {resp.status}]"
                        )
                        return True
                    else:
                        logger.warning(f"[BackendClient] Server returned status {resp.status}")

            except urllib.error.HTTPError as http_err:
                logger.warning(f"[BackendClient] HTTP Error {http_err.code} from backend: {http_err.reason}")
                break  # Don't retry client 4xx errors
            except (urllib.error.URLError, TimeoutError, ConnectionError) as net_err:
                if attempt <= self.max_retries:
                    backoff = 0.5 * attempt
                    logger.debug(f"[BackendClient] Attempt {attempt} failed ({net_err}). Retrying in {backoff}s...")
                    time.sleep(backoff)
                else:
                    logger.warning(
                        f"[BackendClient] Network failure: unable to connect to backend at '{self.api_url}'. "
                        f"Inference continues normally without interruption."
                    )
            except Exception as e:
                logger.error(f"[BackendClient] Error during dispatch: {e}")
                break

        return False
