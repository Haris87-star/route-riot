"""
Route Riot - Real-Time Passenger Detection, Tracking, and Occupancy Monitor
Pipeline:
Android IP Camera -> Ultralytics YOLO26n + ByteTrack -> Line Gate Counting ->
Occupancy Estimation -> Desktop Monitoring HUD -> FastAPI POST /occupancy Dispatcher.
"""

import sys
import time
import argparse
import logging
from pathlib import Path
import cv2
import numpy as np

# Ensure root paths are resolvable
current_dir = Path(__file__).parent.resolve()
sys.path.insert(0, str(current_dir.parent))

from computer_vision.config.settings import VisionSettings
from computer_vision.camera.stream_manager import StreamManager
from computer_vision.detection.detector import PersonDetector, ModelLoadError
from computer_vision.tracking.tracker import PassengerTracker
from computer_vision.counting.counter import PassengerCounter
from computer_vision.occupancy.estimator import OccupancyEstimator
from computer_vision.visualization.overlay import VisualOverlay
from computer_vision.client.api_client import BackendApiClient
from computer_vision.schema.result import DetectionResult, CameraStatus

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] [RouteRiot-CV] - %(message)s",
    datefmt="%H:%M:%S"
)
logger = logging.getLogger("route_riot.cv.main")


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Route Riot - Real-Time Camera Passenger Detection & Counting Module (YOLO26n + ByteTrack)"
    )
    parser.add_argument(
        "--camera-url", "-c",
        type=str,
        default="auto",
        help="IP Camera stream URL (e.g. 'http://192.168.1.150:8080/video', RTSP, device index, or 'auto')"
    )
    parser.add_argument(
        "--api-url",
        type=str,
        default=None,
        help="Route Riot Backend API URL (default: 'http://localhost:8000/occupancy')"
    )
    parser.add_argument(
        "--no-sync",
        action="store_true",
        help="Disable automatic HTTP transmission of occupancy updates to backend"
    )
    parser.add_argument(
        "--bus-id",
        type=str,
        default=None,
        help="Transit vehicle identifier (default: 'RR_BUS_01')"
    )
    parser.add_argument(
        "--bus-capacity",
        type=int,
        default=None,
        help="Configured maximum passenger capacity (default: 50)"
    )
    parser.add_argument(
        "--model", "-m",
        type=str,
        default=None,
        help="Path or name of YOLO model weights (default: 'yolo26n.pt')"
    )
    parser.add_argument(
        "--conf",
        type=float,
        default=None,
        help="Person detection confidence threshold (default: 0.45)"
    )
    parser.add_argument(
        "--device",
        type=str,
        default="auto",
        help="Compute device: 'auto', 'cpu', 'cuda' (default: 'auto')"
    )
    parser.add_argument(
        "--line",
        type=str,
        default=None,
        help="Virtual counting line coordinates as 'x1,y1,x2,y2' (e.g. '150,360,1130,360')"
    )
    parser.add_argument(
        "--headless",
        action="store_true",
        help="Run without displaying OpenCV GUI window (useful for background tasks and servers)"
    )
    parser.add_argument(
        "--check-env",
        action="store_true",
        help="Validate module configuration and exit immediately"
    )
    return parser.parse_args()


def run_pipeline(settings: VisionSettings):
    """Executes the main detection, tracking, counting, and backend dispatch loop."""
    logger.info("=" * 68)
    logger.info(f"Route Riot Vision Pipeline Active | Vehicle: {settings.bus_id}")
    logger.info(f"Camera Source:    {settings.camera_url}")
    logger.info(f"Backend Endpoint: {settings.api_url} (Sync: {settings.enable_api_sync})")
    logger.info(f"Model Architecture: {settings.model_path} ({settings.device})")
    logger.info(f"Vehicle Capacity: {settings.bus_capacity} seats")
    logger.info("Optical Sensing Caveats: Single-camera FOV is subject to occlusion during")
    logger.info("crush load conditions, extreme sunlight contrast, and vehicle doorway angles.")
    logger.info("=" * 68)

    # 1. Initialize Components
    try:
        detector = PersonDetector(
            model_path=settings.model_path,
            conf_threshold=settings.conf_threshold,
            iou_threshold=settings.iou_threshold,
            imgsz=settings.imgsz,
            device=settings.device
        )
    except ModelLoadError as err:
        logger.critical(f"Aborting: {err}")
        return 1

    tracker = PassengerTracker(max_lost_frames=15, max_distance_pixels=100.0)
    counter = PassengerCounter(
        line_start=settings.line_coordinates.start,
        line_end=settings.line_coordinates.end,
        initial_passenger_count=0,
        enable_line_counter=settings.enable_line_counter,
        direction_in=settings.direction_in
    )
    estimator = OccupancyEstimator(bus_capacity=settings.bus_capacity)
    overlay = VisualOverlay(show_line=settings.enable_line_counter, show_hud=True)

    # Backend HTTP Communication Client
    api_client = BackendApiClient(
        api_url=settings.api_url,
        timeout_sec=3.0,
        max_retries=2,
        heartbeat_interval_sec=5.0,
        enabled=settings.enable_api_sync
    )

    stream_manager = StreamManager(
        source=settings.camera_url,
        reconnect_interval_sec=settings.reconnect_interval_sec,
        max_reconnect_attempts=settings.max_reconnect_attempts,
        stream_timeout_sec=settings.stream_timeout_sec,
        use_thread=settings.use_thread_capture,
        preferred_width=settings.frame_width,
        preferred_height=settings.frame_height
    )

    # 2. Connect to Camera Stream
    stream_manager.connect()
    if stream_manager.source != settings.camera_url:
        settings.camera_url = str(stream_manager.source)

    if not settings.headless:
        cv2.namedWindow(settings.window_name, cv2.WINDOW_NORMAL)
        cv2.resizeWindow(settings.window_name, 1280, 720)

    fps_history = []
    prev_time = time.time()

    logger.info("Vision loop running. Press 'q' to quit, 'r' to reset counters.")

    try:
        while True:
            # Read frame from stream manager
            ret, frame = stream_manager.read_frame()

            if not ret or frame is None:
                if not settings.headless:
                    placeholder = np.zeros((720, 1280, 3), dtype=np.uint8)
                    cv2.putText(
                        placeholder,
                        f"CAMERA {stream_manager.status.value}",
                        (380, 340),
                        cv2.FONT_HERSHEY_SIMPLEX,
                        1.2,
                        (0, 0, 240),
                        3,
                        cv2.LINE_AA
                    )
                    cv2.putText(
                        placeholder,
                        f"Target: {stream_manager.source} | Probing devices (indices 2, 1, 0)...",
                        (260, 400),
                        cv2.FONT_HERSHEY_SIMPLEX,
                        0.7,
                        (180, 180, 180),
                        2,
                        cv2.LINE_AA
                    )
                    cv2.imshow(settings.window_name, placeholder)
                    key = cv2.waitKey(100) & 0xFF
                    if key in (ord('q'), 27):
                        break
                time.sleep(0.1)
                continue

            # Update settings camera_url if auto-switched
            if str(stream_manager.source) != str(settings.camera_url):
                settings.camera_url = str(stream_manager.source)

            # Run YOLO Person Detection
            detections, inst_count = detector.detect(frame)

            # Update Multi-Object Tracker (stable IDs)
            matched_detections = tracker.update_from_detections(detections)

            # Update Passenger Counters
            inst_count, net_count, entered, exited = counter.process_frame(matched_detections, tracker)

            # Calculate Occupancy
            percentage, occ_status, is_overcrowded, err_msg = estimator.calculate(
                current_count=inst_count,
                camera_status=stream_manager.status
            )

            # Measure FPS
            now = time.time()
            dt = now - prev_time
            prev_time = now
            current_fps = 1.0 / dt if dt > 0 else 0.0
            fps_history.append(current_fps)
            if len(fps_history) > 15:
                fps_history.pop(0)
            avg_fps = sum(fps_history) / len(fps_history)

            # Dispatch Telemetry to Backend Asynchronously
            # Never blocks video inference; fails gracefully if backend is offline
            if stream_manager.is_connected:
                api_client.send_occupancy_async(
                    bus_id=settings.bus_id,
                    passenger_count=inst_count,
                    capacity=estimator.bus_capacity,
                    source="YOLO_CAMERA"
                )

            # Build Structured Result for HUD
            result = DetectionResult(
                bus_id=settings.bus_id,
                source_type="ip_camera" if "http" in str(settings.camera_url) else "camera_stream",
                instantaneous_passenger_count=inst_count,
                net_tracked_passenger_count=net_count,
                entered_count=entered,
                exited_count=exited,
                bus_capacity=estimator.bus_capacity,
                occupancy_percentage=percentage,
                occupancy_status=occ_status,
                is_overcrowded=is_overcrowded,
                camera_status=stream_manager.status,
                processing_status="OK" if stream_manager.is_connected else stream_manager.status.value,
                fps=round(avg_fps, 1),
                error_message=err_msg,
                active_track_ids=[d.track_id for d in matched_detections if d.track_id is not None],
                detections=matched_detections
            )

            # Render Desktop Visualization HUD
            if not settings.headless:
                annotated = overlay.draw(
                    frame=frame,
                    result=result,
                    tracker=tracker,
                    line_start=settings.line_coordinates.start,
                    line_end=settings.line_coordinates.end
                )

                cv2.imshow(settings.window_name, annotated)

                # Check if user closed window with 'X' button
                try:
                    if cv2.getWindowProperty(settings.window_name, cv2.WND_PROP_VISIBLE) < 1:
                        logger.info("OpenCV display window closed by user.")
                        break
                except Exception:
                    pass

                key = cv2.waitKey(1) & 0xFF
                if key in (ord('q'), 27):
                    logger.info("Exit hotkey ('q' or ESC) pressed by user.")
                    break
                elif key == ord('r'):
                    counter.reset()
                    tracker.reset()
                    logger.info("Passenger counters and track IDs reset.")
                elif key == ord('l'):
                    overlay.show_line = not overlay.show_line
                    logger.info(f"Virtual line visibility: {overlay.show_line}")
                elif key == ord('h'):
                    overlay.show_hud = not overlay.show_hud

    except KeyboardInterrupt:
        logger.info("Keyboard interrupt received.")
    finally:
        logger.info("Releasing camera and terminating pipeline...")
        stream_manager.release()
        if not settings.headless:
            cv2.destroyAllWindows()
        logger.info("Pipeline terminated cleanly.")

    return 0


def main():
    args = parse_arguments()

    line_coords = None
    if args.line:
        try:
            parts = [int(p.strip()) for p in args.line.split(",")]
            if len(parts) == 4:
                from computer_vision.config.settings import LineCoordinates
                line_coords = LineCoordinates(start=(parts[0], parts[1]), end=(parts[2], parts[3]))
        except Exception:
            pass

    overrides = {
        "camera_url": args.camera_url,
        "api_url": args.api_url,
        "enable_api_sync": False if args.no_sync else None,
        "bus_id": args.bus_id,
        "bus_capacity": args.bus_capacity,
        "model_path": args.model,
        "conf_threshold": args.conf,
        "device": args.device,
        "headless": args.headless,
    }
    if line_coords is not None:
        overrides["line_coordinates"] = line_coords

    settings = VisionSettings.load(**overrides)

    if args.check_env:
        logger.info("Pre-flight environment verification:")
        logger.info(f"  - Configured Camera Source: {settings.camera_url}")
        logger.info(f"  - Target Backend API URL:   {settings.api_url}")
        logger.info(f"  - Bus Identifier:           {settings.bus_id}")
        logger.info(f"  - Capacity Limit:           {settings.bus_capacity}")
        logger.info(f"  - Model Path:               {settings.model_path}")
        logger.info(f"  - Device:                   {settings.device}")
        logger.info("Environment verified successfully.")
        return 0

    return run_pipeline(settings)


if __name__ == "__main__":
    sys.exit(main())
