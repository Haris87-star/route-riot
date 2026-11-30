"""
Route Riot - Counting & Tracking Unit Tests
Tests:
- Instantaneous counting logic
- Tracking stability across frames (same person across 15 frames != 15 passengers)
- Stationary person does not trigger new entry
- Virtual line crossing in-direction (entered +1)
- Virtual line crossing out-direction (exited +1)
- Net tracked passenger count computation
"""

import unittest
from computer_vision.schema.result import PersonDetection
from computer_vision.tracking.tracker import PassengerTracker
from computer_vision.counting.counter import PassengerCounter, segments_intersect, get_side_of_line


class TestPassengerCounting(unittest.TestCase):
    def setUp(self):
        self.tracker = PassengerTracker(max_lost_frames=5, max_distance_pixels=100.0)
        # Horizontal line at y=360 from x=100 to x=1000
        self.counter = PassengerCounter(
            line_start=(100, 360),
            line_end=(1000, 360),
            initial_passenger_count=0,
            enable_line_counter=True,
            direction_in="top_to_bottom"
        )

    def test_instantaneous_count_matches_accepted_detections(self):
        """Instantaneous count must strictly match current frame detections."""
        detections = [
            PersonDetection(bbox=(100, 200, 150, 320), confidence=0.92, centroid=(125, 260)),
            PersonDetection(bbox=(300, 200, 350, 320), confidence=0.85, centroid=(325, 260)),
            PersonDetection(bbox=(500, 200, 550, 320), confidence=0.78, centroid=(525, 260)),
        ]
        matched = self.tracker.update_from_detections(detections)
        inst_count, net_count, entered, exited = self.counter.process_frame(matched, self.tracker)

        self.assertEqual(inst_count, 3)
        # No one crossed the line yet
        self.assertEqual(entered, 0)
        self.assertEqual(exited, 0)
        self.assertEqual(net_count, 0)

    def test_repeated_detections_of_same_person_do_not_create_new_passengers(self):
        """
        CRITICAL REQUIREMENT:
        The same person detected across 15 consecutive video frames
        MUST retain the exact same track ID and MUST NOT be counted as 15 new passengers.
        """
        initial_track_id = None
        for frame_idx in range(15):
            # Person standing relatively still at (300, 250) with minor coordinate jitter (+/- 2px)
            cx = 300 + (frame_idx % 3)
            cy = 250 + (frame_idx % 2)
            det = [PersonDetection(bbox=(cx - 20, cy - 50, cx + 20, cy + 50), confidence=0.90, centroid=(cx, cy))]

            matched = self.tracker.update_from_detections(det)
            self.assertEqual(len(matched), 1)

            if initial_track_id is None:
                initial_track_id = matched[0].track_id
            else:
                self.assertEqual(matched[0].track_id, initial_track_id, "Track ID must remain stable across frames!")

            inst_count, net_count, entered, exited = self.counter.process_frame(matched, self.tracker)
            self.assertEqual(inst_count, 1)

        # Unique tracks created should be exactly 1
        self.assertEqual(len(self.tracker.cumulative_unique_ids), 1)
        # Stationary person should never trigger a line entry
        self.assertEqual(entered, 0)
        self.assertEqual(exited, 0)

    def test_stationary_person_does_not_trigger_new_entry(self):
        """A person merely visible inside the frame without crossing the line must not increment entries."""
        for _ in range(10):
            det = [PersonDetection(bbox=(400, 100, 450, 200), confidence=0.95, centroid=(425, 150))]
            matched = self.tracker.update_from_detections(det)
            _, _, entered, _ = self.counter.process_frame(matched, self.tracker)
            self.assertEqual(entered, 0)

    def test_virtual_line_crossing_passenger_in(self):
        """
        Simulates a passenger walking through the bus door from y=340 to y=380,
        crossing the virtual counting line at y=360.
        Must increment entered_count by 1.
        """
        # Frame 1: Person above line at y=340
        d1 = [PersonDetection(bbox=(300, 290, 360, 390), confidence=0.90, centroid=(330, 340))]
        m1 = self.tracker.update_from_detections(d1)
        self.counter.process_frame(m1, self.tracker)
        self.assertEqual(self.counter.entered_count, 0)

        # Frame 2: Person steps across line to y=380
        d2 = [PersonDetection(bbox=(300, 330, 360, 430), confidence=0.90, centroid=(330, 380))]
        m2 = self.tracker.update_from_detections(d2)
        inst, net, entered, exited = self.counter.process_frame(m2, self.tracker)

        self.assertEqual(entered, 1, "Crossing virtual line top->bottom must increment entered count!")
        self.assertEqual(exited, 0)
        self.assertEqual(net, 1)

    def test_virtual_line_crossing_passenger_out(self):
        """
        Simulates a passenger exiting through the bus door from y=380 to y=340,
        crossing the virtual line at y=360.
        Must increment exited_count by 1.
        """
        counter = PassengerCounter(
            line_start=(100, 360),
            line_end=(1000, 360),
            initial_passenger_count=5,  # 5 passengers already inside bus
            direction_in="top_to_bottom"
        )

        # Frame 1: Person below line at y=380
        d1 = [PersonDetection(bbox=(500, 330, 560, 430), confidence=0.90, centroid=(530, 380))]
        m1 = self.tracker.update_from_detections(d1)
        counter.process_frame(m1, self.tracker)
        self.assertEqual(counter.exited_count, 0)

        # Frame 2: Person steps across line to y=340
        d2 = [PersonDetection(bbox=(500, 290, 560, 390), confidence=0.90, centroid=(530, 340))]
        m2 = self.tracker.update_from_detections(d2)
        inst, net, entered, exited = counter.process_frame(m2, self.tracker)

        self.assertEqual(exited, 1, "Crossing virtual line bottom->top must increment exited count!")
        self.assertEqual(entered, 0)
        self.assertEqual(net, 4, "Net count must decrease from 5 to 4 upon passenger exit!")

    def test_line_intersection_math_utility(self):
        """Direct unit test of 2D line intersection predicate."""
        # Intersecting segments
        self.assertTrue(segments_intersect((0, 0), (10, 10), (0, 10), (10, 0)))
        # Non-intersecting parallel segments
        self.assertFalse(segments_intersect((0, 0), (10, 0), (0, 5), (10, 5)))
        # Non-intersecting disjoint segments
        self.assertFalse(segments_intersect((0, 0), (5, 5), (6, 6), (10, 10)))


if __name__ == "__main__":
    unittest.main()
