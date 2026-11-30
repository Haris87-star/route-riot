"""
Route Riot - Passenger Counter Module
Implements:
1. Instantaneous Count: Direct headcount in the active frame.
2. Tracking-Based Count: Net passenger load computed via virtual line crossing (IN vs OUT),
   ensuring the same person across multiple frames is never double-counted.
"""

from typing import Tuple, List, Dict, Optional, Set
import numpy as np
from computer_vision.schema.result import PersonDetection
from computer_vision.tracking.tracker import PassengerTracker, TrackedPassenger


def ccw(A: Tuple[int, int], B: Tuple[int, int], C: Tuple[int, int]) -> bool:
    """Tests whether three 2D points are listed in counter-clockwise order."""
    return (C[1] - A[1]) * (B[0] - A[0]) > (B[1] - A[1]) * (C[0] - A[0])


def segments_intersect(
    A: Tuple[int, int], B: Tuple[int, int],
    C: Tuple[int, int], D: Tuple[int, int]
) -> bool:
    """Returns True if line segment AB intersects with line segment CD."""
    return ccw(A, C, D) != ccw(B, C, D) and ccw(A, B, C) != ccw(A, B, D)


def get_side_of_line(
    P: Tuple[int, int],
    line_start: Tuple[int, int],
    line_end: Tuple[int, int]
) -> float:
    """
    Computes the 2D cross product of vector (line_end - line_start) with (P - line_start).
    For a horizontal line from left to right (line_start.x < line_end.x, line_start.y == line_end.y):
    - Points above the line (smaller y) yield positive cross product (> 0).
    - Points below the line (larger y) yield negative cross product (< 0).
    """
    dx = line_end[0] - line_start[0]
    dy = line_end[1] - line_start[1]
    return (P[0] - line_start[0]) * dy - (P[1] - line_start[1]) * dx


class PassengerCounter:
    """
    Dual-method passenger counter:
    - Method A (Instantaneous): Current frame headcount.
    - Method B (Tracking & Virtual Line): Cumulative entered/exited logic with track stability.
    """

    def __init__(
        self,
        line_start: Tuple[int, int] = (150, 360),
        line_end: Tuple[int, int] = (1130, 360),
        initial_passenger_count: int = 0,
        enable_line_counter: bool = True,
        direction_in: str = "top_to_bottom",  # "top_to_bottom" or "bottom_to_top"
    ):
        self.line_start = line_start
        self.line_end = line_end
        self.enable_line_counter = enable_line_counter
        self.direction_in = direction_in

        # Counters
        self.entered_count = 0
        self.exited_count = 0
        self.initial_count = max(0, initial_passenger_count)

        # Track IDs that have already crossed (prevents jitter / double-counting)
        self.crossed_tracks: Dict[int, str] = {}
        # Cooldown to allow legitimate re-crossing
        self.crossing_cooldown: Dict[int, int] = {}  # track_id -> frame cooldown

    @property
    def net_tracked_count(self) -> int:
        """Net passengers inside the vehicle calculated from line-crossing events."""
        return max(0, self.initial_count + self.entered_count - self.exited_count)

    def count_instantaneous(self, detections: List[PersonDetection]) -> int:
        """Method A: Direct headcount of accepted person detections in the current frame."""
        return len(detections)

    def process_frame(
        self,
        detections: List[PersonDetection],
        tracker: PassengerTracker
    ) -> Tuple[int, int, int, int]:
        """
        Processes a frame with tracking information.
        Returns:
            Tuple[int, int, int, int]:
                (instantaneous_count, net_tracked_count, entered_count, exited_count)
        """
        # Method A: Instantaneous count
        instantaneous_count = len(detections)

        if not self.enable_line_counter:
            return instantaneous_count, self.net_tracked_count, self.entered_count, self.exited_count

        # Decrement cooldowns
        for tid in list(self.crossing_cooldown.keys()):
            self.crossing_cooldown[tid] -= 1
            if self.crossing_cooldown[tid] <= 0:
                del self.crossing_cooldown[tid]

        # Method B: Virtual Line Crossing
        for det in detections:
            tid = det.track_id
            if tid is None:
                continue

            track = tracker.get_track(tid)
            if track is None or len(track.trajectory) < 2:
                continue

            # Need at least two trajectory points to evaluate crossing
            p_prev = track.trajectory[-2]
            p_curr = track.trajectory[-1]

            # Check if trajectory segment intersects the virtual counting line
            if segments_intersect(p_prev, p_curr, self.line_start, self.line_end):
                # Check cooldown to prevent duplicate counts from sensor jitter
                if tid in self.crossing_cooldown:
                    continue

                # Determine direction:
                side_prev = get_side_of_line(p_prev, self.line_start, self.line_end)
                side_curr = get_side_of_line(p_curr, self.line_start, self.line_end)

                # Positive to Negative = Top to Bottom
                # Negative to Positive = Bottom to Top
                if side_prev > 0 and side_curr <= 0:
                    crossing = "top_to_bottom"
                elif side_prev < 0 and side_curr >= 0:
                    crossing = "bottom_to_top"
                else:
                    crossing = None

                if crossing is not None:
                    if crossing == self.direction_in:
                        # Passenger entering
                        self.entered_count += 1
                        track.has_crossed_line = True
                        track.crossing_direction = "IN"
                        self.crossed_tracks[tid] = "IN"
                        self.crossing_cooldown[tid] = 25  # ~1 second cooldown
                    else:
                        # Passenger exiting
                        self.exited_count += 1
                        track.has_crossed_line = True
                        track.crossing_direction = "OUT"
                        self.crossed_tracks[tid] = "OUT"
                        self.crossing_cooldown[tid] = 25

        return (
            instantaneous_count,
            self.net_tracked_count,
            self.entered_count,
            self.exited_count
        )

    def reset(self, initial_count: int = 0):
        """Resets all cumulative counters and crossing registries."""
        self.entered_count = 0
        self.exited_count = 0
        self.initial_count = max(0, initial_count)
        self.crossed_tracks.clear()
        self.crossing_cooldown.clear()
