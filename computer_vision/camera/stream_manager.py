"""
Route Riot - Camera Stream Manager
Robust OpenCV VideoCapture wrapper supporting Android IP Camera streams, RTSP,
webcams, and video files with auto-reconnection and thread-buffered low latency.
"""

import time
import threading
import logging
from typing import Optional, Tuple, Union
import cv2
import numpy as np

from computer_vision.schema.result import CameraStatus

logger = logging.getLogger("route_riot.cv.camera")


class CameraConnectionError(Exception):
    """Raised when camera connection fails or URL is invalid."""
    pass


class StreamManager:
    """
    Manages video stream acquisition from Android IP cameras (e.g. IP Webcam app),
    RTSP feeds, USB webcams, or video files.
    Features:
    - Thread-buffered zero-latency frame grabbing (drops stale frames over Wi-Fi).
    - Status tracking: CONNECTING, CONNECTED, RECONNECTING, DISCONNECTED.
    - Automatic exponential backoff reconnection.
    - Safe resource cleanup.
    """

    def __init__(
        self,
        source: Union[str, int],
        reconnect_interval_sec: float = 3.0,
        max_reconnect_attempts: int = 10,
        stream_timeout_sec: float = 5.0,
        use_thread: bool = True,
        preferred_width: int = 1280,
        preferred_height: int = 720,
    ):
        self.source = self._parse_source(source)
        self.reconnect_interval = reconnect_interval_sec
        self.max_reconnect_attempts = max_reconnect_attempts
        self.stream_timeout_sec = stream_timeout_sec
        self.use_thread = use_thread
        self.preferred_width = preferred_width
        self.preferred_height = preferred_height

        self._cap: Optional[cv2.VideoCapture] = None
        self._status = CameraStatus.DISCONNECTED
        self._reconnect_count = 0
        self._last_frame_time = 0.0

        # Threading state
        self._thread: Optional[threading.Thread] = None
        self._stop_event = threading.Event()
        self._lock = threading.Lock()
        self._latest_frame: Optional[np.ndarray] = None
        self._new_frame_available = False

    @staticmethod
    def _parse_source(source: Union[str, int]) -> Union[str, int]:
        """Converts strings into device identifiers or integer indices."""
        if isinstance(source, str):
            s = source.strip()
            s_lower = s.lower()
            if s_lower in ("droidcam", "droid_cam", "droid"):
                return 1
            if s_lower in ("inbuilt", "integrated", "builtin", "laptop"):
                return 0
            if s_lower in ("auto", "default", "webcam"):
                return "auto"
            if s.isdigit():
                return int(s)
            return s
        return source

    @property
    def status(self) -> CameraStatus:
        return self._status

    @property
    def is_connected(self) -> bool:
        return self._status == CameraStatus.CONNECTED

    def _try_open_single_device(self, index: int) -> Tuple[Optional[cv2.VideoCapture], Optional[np.ndarray]]:
        """
        Attempts to open a specific camera index using DirectShow, Media Foundation,
        and default backends, verifying that a non-empty and non-black frame can actually be captured.
        """
        for api in (cv2.CAP_DSHOW, cv2.CAP_MSMF, cv2.CAP_ANY):
            try:
                cap = cv2.VideoCapture(index, api)
                if cap.isOpened():
                    cap.set(cv2.CAP_PROP_FRAME_WIDTH, self.preferred_width)
                    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, self.preferred_height)
                    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
                    test_frame = None
                    for _ in range(3):
                        ret, frame = cap.read()
                        if ret and frame is not None and frame.size > 0:
                            test_frame = frame
                    if test_frame is not None and np.max(test_frame) > 0:
                        return cap, test_frame
                    cap.release()
            except Exception:
                pass
        return None, None

    def connect(self) -> bool:
        """
        Attempts to initialize cv2.VideoCapture on the configured source.
        Returns True if opened and read a valid test frame.
        """
        self._status = CameraStatus.CONNECTING
        logger.info(f"Connecting to video source: {self.source}")

        # Clean existing capture
        self._release_capture()

        try:
            # Check for invalid empty source
            if not self.source and self.source != 0 and self.source != "auto":
                self._status = CameraStatus.ERROR
                raise CameraConnectionError("Camera source URL/index is empty or null.")

            cap: Optional[cv2.VideoCapture] = None
            test_frame: Optional[np.ndarray] = None

            if isinstance(self.source, int) or self.source == "auto":
                # When auto, probe Inbuilt hardware camera (0, 2) first, then DroidCam (1) as an option
                if self.source == "auto":
                    candidates = [0, 2, 1, 3]
                elif self.source == 1:
                    # Explicit DroidCam requested
                    candidates = [1]
                else:
                    # Inbuilt camera requested (try index 0, then 2)
                    candidates = [self.source, 2 if self.source != 2 else 0]

                for cand in candidates:
                    cap, test_frame = self._try_open_single_device(cand)
                    if cap is not None and test_frame is not None:
                        if self.source != "auto" and cand != self.source:
                            logger.info(
                                f"Connected to camera device index {cand} "
                                f"({test_frame.shape[1]}x{test_frame.shape[0]})."
                            )
                        elif self.source == "auto":
                            logger.info(
                                f"Auto-detected active camera at index {cand} "
                                f"({test_frame.shape[1]}x{test_frame.shape[0]})."
                            )
                        self.source = cand
                        break
            else:
                # URL or video file stream
                cap = cv2.VideoCapture(self.source)
                if cap.isOpened():
                    ret, test_frame = cap.read()
                    if not ret or test_frame is None or test_frame.size == 0:
                        cap.release()
                        cap = None
                        test_frame = None

            if cap is None or test_frame is None:
                self._status = CameraStatus.DISCONNECTED
                logger.warning(f"Could not open or read frames from camera stream: {self.source}")
                return False

            self._cap = cap
            self._status = CameraStatus.CONNECTED
            self._reconnect_count = 0
            self._last_frame_time = time.time()

            with self._lock:
                self._latest_frame = test_frame
                self._new_frame_available = True

            logger.info(f"Successfully connected to camera stream: {test_frame.shape[1]}x{test_frame.shape[0]}")

            # Start background thread if enabled
            if self.use_thread and (self._thread is None or not self._thread.is_alive()):
                self._stop_event.clear()
                self._thread = threading.Thread(target=self._capture_worker, daemon=True)
                self._thread.start()

            return True

        except Exception as exc:
            self._status = CameraStatus.ERROR
            logger.error(f"Error establishing camera connection: {exc}")
            self._release_capture()
            return False

    def _capture_worker(self):
        """
        Background worker that continuously pulls frames from the VideoCapture buffer.
        Eliminates network lag by ensuring the main thread always reads the most recent frame.
        """
        logger.debug("Background frame grabber thread started.")
        consecutive_failures = 0
        while not self._stop_event.is_set():
            if self._cap is None or not self._cap.isOpened():
                time.sleep(0.05)
                continue

            ret, frame = self._cap.read()
            now = time.time()

            if ret and frame is not None and frame.size > 0:
                consecutive_failures = 0
                with self._lock:
                    self._latest_frame = frame
                    self._last_frame_time = now
                    self._new_frame_available = True
                # Small sleep to yield CPU
                time.sleep(0.005)
            else:
                consecutive_failures += 1
                if consecutive_failures >= 6:
                    logger.warning(f"Stream disconnected after {consecutive_failures} failed reads in capture thread.")
                    self._handle_disconnect()
                    break
                time.sleep(0.05)

        logger.debug("Background frame grabber thread terminated.")

    def read_frame(self) -> Tuple[bool, Optional[np.ndarray]]:
        """
        Retrieves the latest available frame.
        If using background thread, returns the freshest cached frame.
        If not using thread, reads directly from cv2.VideoCapture.
        """
        if self._status != CameraStatus.CONNECTED:
            # If reconnecting or disconnected, attempt auto-reconnect if interval elapsed
            self._check_reconnect()
            return False, None

        if self.use_thread:
            # Check for read timeout
            if time.time() - self._last_frame_time > self.stream_timeout_sec:
                logger.warning(f"Stream timeout: no frame received for >{self.stream_timeout_sec}s.")
                self._handle_disconnect()
                return False, None

            with self._lock:
                if self._latest_frame is not None:
                    # Return a copy to avoid race conditions during annotation
                    return True, self._latest_frame.copy()
                return False, None
        else:
            if self._cap is None or not self._cap.isOpened():
                self._handle_disconnect()
                return False, None

            ret, frame = self._cap.read()
            if ret and frame is not None and frame.size > 0:
                self._last_frame_time = time.time()
                return True, frame
            else:
                logger.warning("Failed to read frame directly from stream.")
                self._handle_disconnect()
                return False, None

    def _handle_disconnect(self):
        """Called when a stream read fails or times out."""
        logger.warning(f"Camera stream disconnected! (Attempted on {self.source})")
        self._status = CameraStatus.RECONNECTING
        self._release_capture()

    def _check_reconnect(self):
        """Checks if enough time has passed to attempt a reconnection."""
        if self._status in (CameraStatus.RECONNECTING, CameraStatus.DISCONNECTED):
            now = time.time()
            if now - self._last_frame_time >= self.reconnect_interval:
                self._last_frame_time = now
                if self._reconnect_count < self.max_reconnect_attempts:
                    self._reconnect_count += 1
                    logger.info(f"Reconnection attempt {self._reconnect_count}/{self.max_reconnect_attempts}...")
                    success = self.connect()
                    if not success:
                        self._status = CameraStatus.RECONNECTING
                else:
                    self._status = CameraStatus.DISCONNECTED
                    logger.error(f"Max reconnection attempts ({self.max_reconnect_attempts}) reached. Stopping retries.")

    def _release_capture(self):
        """Safely closes OpenCV VideoCapture."""
        if self._cap is not None:
            try:
                self._cap.release()
            except Exception:
                pass
            self._cap = None

    def release(self):
        """Completely terminates background threads and releases capture resources."""
        logger.info("Releasing camera stream resources...")
        self._stop_event.set()
        if self._thread is not None and self._thread.is_alive():
            self._thread.join(timeout=2.0)
            self._thread = None

        self._release_capture()
        self._status = CameraStatus.DISCONNECTED
        with self._lock:
            self._latest_frame = None

    def __enter__(self):
        self.connect()
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        self.release()
