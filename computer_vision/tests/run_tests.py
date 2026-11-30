"""
Route Riot - Unified Test Runner for Computer Vision Module
Executes all unit and integration test suites:
- test_detection.py
- test_counting.py
- test_occupancy.py
- test_camera.py
"""

import sys
import unittest
from pathlib import Path

# Add project root to sys.path
root_dir = Path(__file__).parent.parent.parent.resolve()
sys.path.insert(0, str(root_dir))


def main():
    print("=" * 70)
    print("ROUTE RIOT - COMPUTER VISION MODULE TEST SUITE")
    print("=" * 70)

    loader = unittest.TestLoader()
    test_dir = Path(__file__).parent

    suite = unittest.TestSuite()
    suite.addTests(loader.discover(start_dir=str(test_dir), pattern="test_*.py"))

    runner = unittest.TextTestRunner(verbosity=2)
    result = runner.run(suite)

    print("=" * 70)
    print(f"Tests Run: {result.testsRun}")
    print(f"Failures:  {len(result.failures)}")
    print(f"Errors:    {len(result.errors)}")
    print("=" * 70)

    if result.wasSuccessful():
        print("ALL COMPUTER VISION MODULE TESTS PASSED SUCCESSFULLY!")
        return 0
    else:
        print("TESTS FAILED - PLEASE REVIEW LOGS.")
        return 1


if __name__ == "__main__":
    sys.exit(main())
