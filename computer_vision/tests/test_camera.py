"""
Route Riot - Camera Stream Manager Unit Tests
Tests:
- Invalid camera stream URL handling
- Network disconnection detection and status transition
- Safe resource cleanup and context manager operation
"""

import unittest
from computer_vision.camera.stream_manager import StreamManager, CameraConnectionError
from computer_vision.schema.result import CameraStatus


class TestStreamManager(unittest.TestCase):
    def test_invalid_camera_url_does_not_crash(self):
        """
        An unresolvable or invalid camera stream URL must fail gracefully,
        set status to DISCONNECTED or ERROR, and return (False, None) on read.
        """
        invalid_url = "invalid_protocol://unresolvable_camera_feed.mjpg"
        mgr = StreamManager(
            source=invalid_url,
            reconnect_interval_sec=10.0,
            max_reconnect_attempts=1,
            stream_timeout_sec=1.0,
            use_thread=False
        )

        success = mgr.connect()
        self.assertFalse(success, "Connecting to non-existent camera must return False")
        self.assertIn(mgr.status, (CameraStatus.DISCONNECTED, CameraStatus.ERROR))

        ret, frame = mgr.read_frame()
        self.assertFalse(ret)
        self.assertIsNone(frame)
        mgr.release()

    def test_empty_source_url_handling(self):
        """Empty string source should be flagged as error."""
        mgr = StreamManager(source="", use_thread=False)
        success = mgr.connect()
        self.assertFalse(success)
        self.assertEqual(mgr.status, CameraStatus.ERROR)
        mgr.release()

    def test_context_manager_cleanup(self):
        """Verifies context manager safely connects and cleans up resources on exit."""
        with StreamManager(source="non_existent_file.mp4", use_thread=False) as mgr:
            self.assertFalse(mgr.is_connected)

        # After exiting with-block, should be safely released
        self.assertEqual(mgr.status, CameraStatus.DISCONNECTED)

    def test_source_parsing_numeric_string_to_int(self):
        """Source '0' or '1' should parse to integer index for webcams."""
        mgr = StreamManager(source="0", use_thread=False)
        self.assertEqual(mgr.source, 0)

        mgr_ip = StreamManager(source="http://192.168.1.100:8080/video", use_thread=False)
        self.assertEqual(mgr_ip.source, "http://192.168.1.100:8080/video")


if __name__ == "__main__":
    unittest.main()
