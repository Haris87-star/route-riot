"""
Route Riot - Desktop HUD & Visualization Overlay
Renders bounding boxes, trajectories, virtual counting line, and a comprehensive
telemetry dashboard onto the OpenCV video frame.
"""

from typing import List, Tuple, Optional
import cv2
import numpy as np

from computer_vision.schema.result import DetectionResult, CameraStatus, OccupancyLevel
from computer_vision.tracking.tracker import PassengerTracker


class VisualOverlay:
    """
    Renders the monitoring HUD, bounding boxes, labels, and virtual counting line.
    """

    # Semantic BGR Color Definitions
    COLOR_BG_DARK = (20, 24, 33)        # Slate Dark
    COLOR_HEADER = (15, 23, 42)         # Deep Navy
    COLOR_WHITE = (255, 255, 255)
    COLOR_TEXT_DIM = (180, 190, 205)

    COLOR_LOW = (50, 205, 50)          # Green
    COLOR_MODERATE = (0, 190, 255)      # Amber
    COLOR_HIGH = (0, 120, 255)          # Orange
    COLOR_FULL = (50, 50, 240)          # Red
    COLOR_LINE = (255, 220, 0)          # Cyan-Yellow

    def __init__(self, show_line: bool = False, show_hud: bool = True):
        self.show_line = show_line
        self.show_hud = show_hud

    @staticmethod
    def _get_status_color(status: OccupancyLevel) -> Tuple[int, int, int]:
        if status == OccupancyLevel.LOW:
            return (50, 205, 50)
        elif status == OccupancyLevel.MODERATE:
            return (0, 190, 255)
        elif status == OccupancyLevel.HIGH:
            return (0, 120, 255)
        else:
            return (50, 50, 240)

    @staticmethod
    def _get_camera_color(cam_status: CameraStatus) -> Tuple[int, int, int]:
        if cam_status == CameraStatus.CONNECTED:
            return (50, 205, 50)
        elif cam_status in (CameraStatus.CONNECTING, CameraStatus.RECONNECTING):
            return (0, 190, 255)
        else:
            return (50, 50, 240)

    def draw(
        self,
        frame: np.ndarray,
        result: DetectionResult,
        tracker: Optional[PassengerTracker] = None,
        line_start: Optional[Tuple[int, int]] = None,
        line_end: Optional[Tuple[int, int]] = None,
    ) -> np.ndarray:
        """Draws all detection boxes, tracks, lines, and HUD telemetry on the frame."""
        if frame is None or frame.size == 0:
            return frame

        annotated = frame.copy()
        h, w = annotated.shape[:2]

        # 1. Clean Viewfinder (Zero line obstruction across screen)
        # Note: Line gate drawing is removed so camera display remains 100% clear.

        # 2. Draw Bounding Boxes and Trajectories
        status_color = self._get_status_color(result.occupancy_status)

        for det in result.detections:
            x1, y1, x2, y2 = det.bbox
            tid = det.track_id
            cx, cy = det.centroid

            # Draw styled bounding box
            cv2.rectangle(annotated, (x1, y1), (x2, y2), status_color, 2, cv2.LINE_AA)

            # Centroid point
            cv2.circle(annotated, (cx, cy), 4, (0, 255, 255), -1)

            # Trajectory trail from tracker
            if tracker and tid is not None:
                track = tracker.get_track(tid)
                if track and len(track.trajectory) > 1:
                    pts = np.array(track.trajectory, np.int32).reshape((-1, 1, 2))
                    cv2.polylines(annotated, [pts], False, (255, 255, 0), 2, cv2.LINE_AA)

            # Label banner above bounding box
            label = f"Person #{tid}" if tid is not None else "Person"
            label_conf = f"{label} ({det.confidence:.2f})"

            (lw, lh), _ = cv2.getTextSize(label_conf, cv2.FONT_HERSHEY_SIMPLEX, 0.48, 1)
            cv2.rectangle(
                annotated,
                (x1, y1 - lh - 8),
                (x1 + lw + 8, y1),
                status_color,
                -1
            )
            cv2.putText(
                annotated,
                label_conf,
                (x1 + 4, y1 - 4),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.48,
                (0, 0, 0),
                1,
                cv2.LINE_AA
            )

        # 3. Draw HUD Dashboard (if enabled)
        if self.show_hud:
            annotated = self._render_hud(annotated, result, w, h)

        return annotated

    def _render_hud(
        self,
        frame: np.ndarray,
        result: DetectionResult,
        width: int,
        height: int
    ) -> np.ndarray:
        # A. Top Navigation Bar (Semi-transparent)
        header_h = 44
        header_overlay = frame.copy()
        cv2.rectangle(header_overlay, (0, 0), (width, header_h), self.COLOR_HEADER, -1)
        cv2.addWeighted(header_overlay, 0.85, frame, 0.15, 0, frame)

        # Brand / Bus ID
        cv2.putText(
            frame,
            f"ROUTE RIOT  |  BUS: {result.bus_id}",
            (16, 28),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.65,
            self.COLOR_WHITE,
            2,
            cv2.LINE_AA
        )

        # Camera Status Badge
        cam_col = self._get_camera_color(result.camera_status)
        cam_text = f"CAM: {result.camera_status.value}"
        cv2.putText(
            frame,
            cam_text,
            (width - 320, 28),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.55,
            cam_col,
            2,
            cv2.LINE_AA
        )

        # Processing FPS
        cv2.putText(
            frame,
            f"FPS: {result.fps:.1f}",
            (width - 130, 28),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.55,
            (0, 255, 200),
            2,
            cv2.LINE_AA
        )

        # B. Telemetry Card (Left Panel)
        card_w, card_h = 280, 210
        card_x, card_y = 16, 56

        card_overlay = frame.copy()
        cv2.rectangle(
            card_overlay,
            (card_x, card_y),
            (card_x + card_w, card_y + card_h),
            self.COLOR_BG_DARK,
            -1
        )
        cv2.addWeighted(card_overlay, 0.82, frame, 0.18, 0, frame)
        cv2.rectangle(
            frame,
            (card_x, card_y),
            (card_x + card_w, card_y + card_h),
            (60, 75, 95),
            1
        )

        # Instantaneous & Net Count
        status_col = self._get_status_color(result.occupancy_status)

        cv2.putText(
            frame,
            "PASSENGER OCCUPANCY",
            (card_x + 14, card_y + 24),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.48,
            self.COLOR_TEXT_DIM,
            1,
            cv2.LINE_AA
        )

        cv2.putText(
            frame,
            f"Instant: {result.instantaneous_passenger_count}",
            (card_x + 14, card_y + 54),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.75,
            self.COLOR_WHITE,
            2,
            cv2.LINE_AA
        )

        cv2.putText(
            frame,
            f"Net Tracked: {result.net_tracked_passenger_count} (In: {result.entered_count} | Out: {result.exited_count})",
            (card_x + 14, card_y + 80),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.44,
            self.COLOR_TEXT_DIM,
            1,
            cv2.LINE_AA
        )

        cv2.putText(
            frame,
            f"Capacity: {result.instantaneous_passenger_count} / {result.bus_capacity} seats",
            (card_x + 14, card_y + 106),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.50,
            self.COLOR_WHITE,
            1,
            cv2.LINE_AA
        )

        # Occupancy Percentage Bar
        bar_x = card_x + 14
        bar_y = card_y + 122
        bar_w = card_w - 28
        bar_h = 16

        cv2.rectangle(frame, (bar_x, bar_y), (bar_x + bar_w, bar_y + bar_h), (50, 55, 65), -1)

        pct = result.occupancy_percentage
        fill_ratio = min(1.0, max(0.0, pct / 100.0))
        filled_w = int(bar_w * fill_ratio)
        if filled_w > 0:
            cv2.rectangle(frame, (bar_x, bar_y), (bar_x + filled_w, bar_y + bar_h), status_col, -1)

        # Percentage label & Status Badge
        cv2.putText(
            frame,
            f"{pct:.1f}%  [{result.occupancy_status.value}]",
            (bar_x, bar_y + bar_h + 20),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.55,
            status_col,
            2,
            cv2.LINE_AA
        )

        # Active Track IDs
        active_ids_str = ", ".join(f"#{tid}" for tid in result.active_track_ids[:6])
        if not active_ids_str:
            active_ids_str = "None"
        cv2.putText(
            frame,
            f"Tracks: {active_ids_str}",
            (card_x + 14, card_y + card_h - 14),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.42,
            self.COLOR_TEXT_DIM,
            1,
            cv2.LINE_AA
        )

        # C. Bottom Controls Legend
        footer_y = height - 12
        cv2.putText(
            frame,
            "[Q] Quit  |  [R] Reset Counters  |  [L] Toggle Line  |  [H] Toggle HUD",
            (16, footer_y),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.42,
            (160, 160, 160),
            1,
            cv2.LINE_AA
        )

        return frame
