"""
Route Riot - Object Tracking Module
Maintains stable track IDs across consecutive frames, builds trajectory histories,
and tracks passenger movement paths.
"""

import math
from typing import Dict, List, Tuple, Optional
import numpy as np
from computer_vision.schema.result import PersonDetection


class TrackedPassenger:
    """Represents a single tracked person over time."""

    def __init__(self, track_id: int, bbox: Tuple[int, int, int, int], centroid: Tuple[int, int], confidence: float):
        self.track_id = track_id
        self.bbox = bbox
        self.centroid = centroid
        self.confidence = confidence
        self.trajectory: List[Tuple[int, int]] = [centroid]  # Centroid history
        self.frames_since_seen = 0
        self.total_frames_seen = 1
        self.has_crossed_line = False
        self.crossing_direction: Optional[str] = None  # "IN" or "OUT"

    def update(self, bbox: Tuple[int, int, int, int], centroid: Tuple[int, int], confidence: float):
        self.bbox = bbox
        self.centroid = centroid
        self.confidence = confidence
        self.trajectory.append(centroid)
        # Keep trajectory buffer bounded (last 30 points)
        if len(self.trajectory) > 30:
            self.trajectory.pop(0)
        self.frames_since_seen = 0
        self.total_frames_seen += 1


class PassengerTracker:
    """
    Maintains persistent person identities across frames.
    Can either use native Ultralytics track IDs (from ByteTrack) or IoU/Centroid association.
    """

    def __init__(self, max_lost_frames: int = 15, max_distance_pixels: float = 80.0):
        self.max_lost_frames = max_lost_frames
        self.max_distance_pixels = max_distance_pixels
        self.tracks: Dict[int, TrackedPassenger] = {}
        self.next_track_id = 1
        self.cumulative_unique_ids = set()

    def update_from_detections(self, detections: List[PersonDetection]) -> List[PersonDetection]:
        """
        Updates tracking state with the latest frame's detections.
        If detection already has a track_id (e.g. from Ultralytics ByteTrack), uses it.
        Otherwise associates detections to existing tracks using Euclidean centroid distance & IoU.
        """
        # Increment lost counter for existing tracks
        for t in self.tracks.values():
            t.frames_since_seen += 1

        matched_detections: List[PersonDetection] = []

        # Check if detections already have track IDs assigned by Ultralytics
        has_builtin_ids = any(d.track_id is not None for d in detections)

        if has_builtin_ids:
            # Detections already have track IDs from YOLO track()
            for d in detections:
                tid = d.track_id
                if tid is None:
                    continue
                if tid in self.tracks:
                    self.tracks[tid].update(d.bbox, d.centroid, d.confidence)
                else:
                    self.tracks[tid] = TrackedPassenger(tid, d.bbox, d.centroid, d.confidence)
                    self.cumulative_unique_ids.add(tid)
                matched_detections.append(d)
        else:
            # Manual Centroid Association
            unmatched_detections = list(detections)
            active_tracks = [t for t in self.tracks.values() if t.frames_since_seen <= self.max_lost_frames]

            for track in active_tracks:
                if not unmatched_detections:
                    break

                # Find closest detection
                best_idx = -1
                min_dist = float("inf")
                for i, det in enumerate(unmatched_detections):
                    dist = math.dist(track.centroid, det.centroid)
                    if dist < min_dist and dist <= self.max_distance_pixels:
                        min_dist = dist
                        best_idx = i

                if best_idx != -1:
                    matched_det = unmatched_detections.pop(best_idx)
                    matched_det.track_id = track.track_id
                    track.update(matched_det.bbox, matched_det.centroid, matched_det.confidence)
                    matched_detections.append(matched_det)

            # Any remaining unmatched detections are new passengers
            for new_det in unmatched_detections:
                new_id = self.next_track_id
                self.next_track_id += 1
                new_det.track_id = new_id
                self.tracks[new_id] = TrackedPassenger(new_id, new_det.bbox, new_det.centroid, new_det.confidence)
                self.cumulative_unique_ids.add(new_id)
                matched_detections.append(new_det)

        # Prune tracks that have been lost for too long
        dead_ids = [tid for tid, t in self.tracks.items() if t.frames_since_seen > self.max_lost_frames]
        for tid in dead_ids:
            del self.tracks[tid]

        return matched_detections

    def get_track(self, track_id: int) -> Optional[TrackedPassenger]:
        return self.tracks.get(track_id)

    def get_active_tracks(self) -> List[TrackedPassenger]:
        return [t for t in self.tracks.values() if t.frames_since_seen == 0]

    def reset(self):
        """Clears all tracking history and IDs."""
        self.tracks.clear()
        self.next_track_id = 1
        self.cumulative_unique_ids.clear()
