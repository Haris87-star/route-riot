"""
Route Riot - Occupancy Estimator Unit Tests
Tests:
- Standard capacity calculations and status classifications (LOW, MODERATE, HIGH, FULL)
- Zero capacity handling (avoids ZeroDivisionError)
- Invalid / negative capacity handling
- Count exceeding legal capacity (Overcrowded / Crush load >100%)
- Missing / zero detections
- Camera disconnection state (retention of last valid reading)
"""

import unittest
from computer_vision.schema.result import OccupancyLevel, CameraStatus
from computer_vision.occupancy.estimator import OccupancyEstimator


class TestOccupancyEstimator(unittest.TestCase):
    def setUp(self):
        self.estimator = OccupancyEstimator(bus_capacity=50)

    def test_standard_occupancy_calculations(self):
        """Verifies calculation of percentages and semantic crowding levels."""
        # 15 passengers out of 50 = 30.0% (<50% -> LOW)
        pct, status, overcrowded, err = self.estimator.calculate(15)
        self.assertEqual(pct, 30.0)
        self.assertEqual(status, OccupancyLevel.LOW)
        self.assertFalse(overcrowded)
        self.assertIsNone(err)

        # 30 passengers out of 50 = 60.0% (50-75% -> MODERATE)
        pct, status, overcrowded, err = self.estimator.calculate(30)
        self.assertEqual(pct, 60.0)
        self.assertEqual(status, OccupancyLevel.MODERATE)
        self.assertFalse(overcrowded)

        # 42 passengers out of 50 = 84.0% (75-95% -> HIGH)
        pct, status, overcrowded, err = self.estimator.calculate(42)
        self.assertEqual(pct, 84.0)
        self.assertEqual(status, OccupancyLevel.HIGH)
        self.assertFalse(overcrowded)

        # 48 passengers out of 50 = 96.0% (>=95% -> FULL)
        pct, status, overcrowded, err = self.estimator.calculate(48)
        self.assertEqual(pct, 96.0)
        self.assertEqual(status, OccupancyLevel.FULL)
        self.assertFalse(overcrowded)

    def test_zero_capacity_avoids_division_by_zero(self):
        """Capacity configured to 0 MUST NOT raise ZeroDivisionError."""
        est_zero = OccupancyEstimator(bus_capacity=0)
        pct, status, overcrowded, err = est_zero.calculate(10)

        self.assertEqual(pct, 0.0)
        self.assertEqual(status, OccupancyLevel.UNKNOWN)
        self.assertFalse(overcrowded)
        self.assertIn("ZeroCapacityError", err)

    def test_invalid_negative_capacity_handled_safely(self):
        """Negative capacity input should be defaulted safely without crashing."""
        est_neg = OccupancyEstimator(bus_capacity=-10)
        self.assertGreater(est_neg.bus_capacity, 0)
        pct, status, overcrowded, _ = est_neg.calculate(20)
        self.assertEqual(pct, 40.0)

    def test_count_exceeding_capacity_crush_load(self):
        """Passengers exceeding capacity (>100%) must report exact percentage and set is_overcrowded flag."""
        # 60 passengers in 50 capacity vehicle = 120.0%
        pct, status, overcrowded, err = self.estimator.calculate(60)

        self.assertEqual(pct, 120.0)
        self.assertEqual(status, OccupancyLevel.FULL)
        self.assertTrue(overcrowded)
        self.assertIsNotNone(err)

    def test_missing_or_zero_detections(self):
        """Zero passengers or None count should produce 0.0% LOW."""
        pct, status, overcrowded, err = self.estimator.calculate(0)
        self.assertEqual(pct, 0.0)
        self.assertEqual(status, OccupancyLevel.LOW)
        self.assertFalse(overcrowded)

        pct, status, overcrowded, err = self.estimator.calculate(-5)
        self.assertEqual(pct, 0.0)
        self.assertEqual(status, OccupancyLevel.LOW)

    def test_camera_disconnection_retains_cached_state(self):
        """During network/camera disconnect, estimator returns last known valid reading with warning."""
        # First record valid telemetry: 35 passengers = 70.0%
        self.estimator.calculate(35, CameraStatus.CONNECTED)

        # Now simulate camera disconnection
        pct, status, overcrowded, err = self.estimator.calculate(
            current_count=0,
            camera_status=CameraStatus.DISCONNECTED
        )
        self.assertEqual(pct, 70.0, "Must retain cached percentage during camera drop!")
        self.assertEqual(status, OccupancyLevel.MODERATE)
        self.assertIn("DISCONNECTED", err)


if __name__ == "__main__":
    unittest.main()
