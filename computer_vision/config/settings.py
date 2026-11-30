"""
Route Riot - Computer Vision Configuration
Loads settings from environment variables, YAML configuration file, and CLI overrides.
"""

import os
from pathlib import Path
from typing import Tuple, List, Optional
import yaml
from pydantic import BaseModel, Field


class LineCoordinates(BaseModel):
    start: Tuple[int, int] = (150, 360)
    end: Tuple[int, int] = (1130, 360)


class VisionSettings(BaseModel):
    # Bus Telemetry
    bus_id: str = Field(default="BMTC_356C_VAJRA", description="Transit fleet vehicle identifier")
    bus_capacity: int = Field(default=55, ge=1, description="Total legal passenger capacity")

    # Backend API Synchronization
    api_url: str = Field(default="http://localhost:8000/occupancy", description="FastAPI POST /occupancy endpoint")
    enable_api_sync: bool = Field(default=True, description="Enable real-time telemetry dispatch to backend")

    # Camera Stream Configuration
    camera_url: str = Field(
        default="0",
        description="Camera source: IP stream (http://.../video), RTSP, webcam index, or video file"
    )
    reconnect_interval_sec: float = Field(default=3.0, ge=0.5, description="Seconds to wait between reconnect attempts")
    max_reconnect_attempts: int = Field(default=10, ge=1, description="Max connection retries before failing")
    stream_timeout_sec: float = Field(default=5.0, ge=1.0, description="Read timeout for network stream")
    frame_width: int = Field(default=1280, description="Preferred frame width")
    frame_height: int = Field(default=720, description="Preferred frame height")
    use_thread_capture: bool = Field(default=True, description="Use threaded frame grabber to eliminate IP latency")

    # YOLO Detection Configuration (Ultralytics YOLO26n + ByteTrack)
    model_path: str = Field(default="yolo26n.pt", description="Path or model name for Ultralytics weights (yolo26n.pt / yolo11n.pt)")
    conf_threshold: float = Field(default=0.48, ge=0.05, le=1.0, description="Person detection confidence cutoff")
    iou_threshold: float = Field(default=0.40, ge=0.05, le=1.0, description="NMS IoU threshold")
    imgsz: int = Field(default=384, ge=320, le=1280, description="Inference image resolution (optimized for high FPS)")
    device: str = Field(default="auto", description="Compute device: 'auto', 'cpu', 'cuda', 'mps'")
    target_classes: List[int] = Field(default=[0], description="Target COCO class IDs (0 = person)")

    # Tracking & Counting Configuration
    tracker_type: str = Field(default="bytetrack.yaml", description="Tracker config file (bytetrack.yaml)")
    enable_line_counter: bool = Field(default=False, description="Enable virtual line crossing detection")
    line_coordinates: LineCoordinates = Field(default_factory=LineCoordinates)
    line_orientation: str = Field(default="horizontal", description="'horizontal' or 'vertical'")
    direction_in: str = Field(default="top_to_bottom", description="Crossing direction indicating passenger IN")
    direction_out: str = Field(default="bottom_to_top", description="Crossing direction indicating passenger OUT")

    # Display & Output
    show_window: bool = Field(default=True, description="Render interactive desktop GUI window")
    window_name: str = Field(default="Route Riot - Live Passenger Monitor", description="OpenCV window title")
    headless: bool = Field(default=False, description="Run headless without cv2.imshow (for tests/servers)")

    @classmethod
    def load(cls, config_path: Optional[Path] = None, **overrides) -> "VisionSettings":
        """
        Loads settings in order of precedence:
        1. Explicit overrides (e.g. from CLI arguments)
        2. Environment variables
        3. YAML config file
        4. Default values
        """
        data = {}

        # 1. Load from YAML file if available
        if config_path is None:
            config_path = Path(__file__).parent / "config.yaml"

        if config_path.exists():
            try:
                with open(config_path, "r", encoding="utf-8") as f:
                    yaml_data = yaml.safe_load(f) or {}

                if "edge_device" in yaml_data:
                    data["bus_id"] = yaml_data["edge_device"].get("sensor_id", "RR_BUS_01")
                    data["bus_capacity"] = yaml_data["edge_device"].get("capacity", 50)
                if "backend" in yaml_data:
                    data["api_url"] = yaml_data["backend"].get("ingest_url", "http://localhost:8000/occupancy")
                if "video_source" in yaml_data:
                    src = yaml_data["video_source"]
                    url = src.get("rtsp_url") or src.get("source_path") or str(src.get("camera_index", 0))
                    data["camera_url"] = url
                    data["frame_width"] = src.get("frame_width", 1280)
                    data["frame_height"] = src.get("frame_height", 720)
                if "detection" in yaml_data:
                    det = yaml_data["detection"]
                    data["model_path"] = det.get("model_weights", "yolo26n.pt")
                    data["conf_threshold"] = det.get("confidence_threshold", 0.45)
                    data["iou_threshold"] = det.get("iou_threshold", 0.45)
                    data["target_classes"] = det.get("target_classes", [0])
                if "tracking" in yaml_data:
                    data["tracker_type"] = yaml_data["tracking"].get("tracker_type", "bytetrack.yaml")
                if "counting" in yaml_data:
                    cnt = yaml_data["counting"]
                    data["line_orientation"] = cnt.get("line_orientation", "horizontal")
                    if "line_coordinates" in cnt:
                        coords = cnt["line_coordinates"]
                        data["line_coordinates"] = LineCoordinates(
                            start=tuple(coords.get("start", [150, 360])),
                            end=tuple(coords.get("end", [1130, 360]))
                        )
                    data["direction_in"] = cnt.get("direction_in", "top_to_bottom")
                    data["direction_out"] = cnt.get("direction_out", "bottom_to_top")
            except Exception:
                pass

        # 2. Check Environment Variables
        env_camera_url = os.getenv("ROUTE_RIOT_CAMERA_URL") or os.getenv("CAMERA_URL")
        if env_camera_url:
            data["camera_url"] = env_camera_url

        env_api_url = os.getenv("ROUTE_RIOT_API_URL")
        if env_api_url:
            data["api_url"] = env_api_url

        env_bus_id = os.getenv("ROUTE_RIOT_BUS_ID")
        if env_bus_id:
            data["bus_id"] = env_bus_id

        env_capacity = os.getenv("ROUTE_RIOT_BUS_CAPACITY")
        if env_capacity:
            try:
                data["bus_capacity"] = int(env_capacity)
            except ValueError:
                pass

        env_model_path = os.getenv("ROUTE_RIOT_MODEL_PATH")
        if env_model_path:
            data["model_path"] = env_model_path

        env_conf = os.getenv("ROUTE_RIOT_CONF_THRESHOLD")
        if env_conf:
            try:
                data["conf_threshold"] = float(env_conf)
            except ValueError:
                pass

        env_headless = os.getenv("ROUTE_RIOT_HEADLESS")
        if env_headless:
            data["headless"] = env_headless.lower() in ("true", "1", "yes")

        # 3. Apply Explicit Overrides (CLI args)
        for key, value in overrides.items():
            if value is not None:
                data[key] = value

        # Ensure model_path resolves
        model_path = data.get("model_path", "yolo26n.pt")
        cv_dir = Path(__file__).resolve().parent.parent
        candidates = [
            Path(model_path),
            cv_dir / model_path,
            cv_dir / Path(model_path).name,
            cv_dir / "yolo26n.pt",
            cv_dir.parent / "computer_vision" / "yolo26n.pt",
            cv_dir / "yolo11n.pt",
        ]
        found_model = None
        for c in candidates:
            if c.is_file():
                found_model = str(c.resolve())
                break
        if found_model:
            data["model_path"] = found_model

        return cls(**data)
