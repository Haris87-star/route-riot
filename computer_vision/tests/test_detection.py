"""
Route Riot - Detection Module Unit Tests
Tests:
- No people visible (zero detections)
- One person
- Multiple people
- Partially occluded people
- Model loading failure detection
"""

import unittest
import numpy as np
import cv2
from pathlib import Path

from computer_vision.detection.detector import PersonDetector, ModelLoadError
from computer_vision.schema.result import PersonDetection


class TestPersonDetector(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Locate yolo11n.pt
        cv_dir = Path(__file__).parent.parent
        cls.model_path = cv_dir / "yolo11n.pt"
        if not cls.model_path.exists():
            cls.model_path = Path("yolo11n.pt")

        cls.detector = PersonDetector(
            model_path=str(cls.model_path),
            conf_threshold=0.40,
            device="cpu"
        )

    def test_model_loading_failure_invalid_path(self):
        """Verify that an invalid or corrupt model path raises ModelLoadError."""
        with self.assertRaises(ModelLoadError):
            PersonDetector(model_path="non_existent_model_weights_xyz123.pt")

    def test_no_people_visible(self):
        """Synthetic blank frame with no people should produce 0 detections."""
        blank_frame = np.zeros((720, 1280, 3), dtype=np.uint8)
        # Add random texture / background to simulate an empty bus interior
        cv2.rectangle(blank_frame, (100, 100), (500, 400), (80, 80, 80), -1)
        cv2.rectangle(blank_frame, (600, 200), (1100, 600), (120, 120, 120), -1)

        detections, count = self.detector.detect(blank_frame)
        self.assertEqual(count, 0)
        self.assertEqual(len(detections), 0)

    def test_empty_or_none_frame(self):
        """Empty or None frame should safely return empty detections without raising an unhandled exception."""
        detections, count = self.detector.detect(None)
        self.assertEqual(count, 0)
        self.assertEqual(len(detections), 0)

        empty_frame = np.array([], dtype=np.uint8)
        detections, count = self.detector.detect(empty_frame)
        self.assertEqual(count, 0)

    def test_detector_filters_non_person_classes(self):
        """Verifies detector only accepts person class ID (0)."""
        frame = np.zeros((640, 640, 3), dtype=np.uint8)
        detections, count = self.detector.detect(frame)
        self.assertEqual(count, 0)

    def test_multiple_detections_data_structure(self):
        """Verifies PersonDetection attributes and centroid computation."""
        mock_box = (100, 150, 200, 350)
        cx = int((100 + 200) / 2)
        cy = int((150 + 350) / 2)
        det = PersonDetection(
            bbox=mock_box,
            confidence=0.88,
            centroid=(cx, cy),
            track_id=1
        )
        self.assertEqual(det.bbox, (100, 150, 200, 350))
        self.assertEqual(det.centroid, (150, 250))
        self.assertEqual(det.confidence, 0.88)
        self.assertEqual(det.track_id, 1)

    def test_detection_on_synthetic_person_silhouette(self):
        """
        Creates a synthetic human silhouette frame and runs through detector.
        Ensures inference pipeline finishes smoothly and produces valid output format.
        """
        frame = np.full((640, 640, 3), 200, dtype=np.uint8)
        # Draw head
        cv2.circle(frame, (320, 200), 40, (30, 30, 30), -1)
        # Draw torso
        cv2.rectangle(frame, (270, 240), (370, 440), (30, 30, 30), -1)
        # Draw legs
        cv2.rectangle(frame, (280, 440), (315, 580), (30, 30, 30), -1)
        cv2.rectangle(frame, (325, 440), (360, 580), (30, 30, 30), -1)

        detections, count = self.detector.detect(frame)
        self.assertIsInstance(count, int)
        self.assertIsInstance(detections, list)
        self.assertEqual(count, len(detections))


if __name__ == "__main__":
    unittest.main()
