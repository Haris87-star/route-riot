"""
Route Riot - Occupancy Estimator Module
Calculates vehicle capacity percentages, crowding classifications,
and robustly handles edge conditions (zero capacity, negative capacity, crush loads, camera drops).
"""

import logging
from typing import Optional, Tuple
from computer_vision.schema.result import OccupancyLevel, CameraStatus

logger = logging.getLogger("route_riot.cv.occupancy")


class InvalidCapacityError(ValueError):
    """Raised when configured vehicle capacity is illegal (<= 0)."""
    pass


class OccupancyEstimator:
    """
    Computes occupancy metrics based on legal vehicle capacity.
    Formula: occupancy_percentage = (current_count / bus_capacity) * 100
    """

    def __init__(self, bus_capacity: int = 50):
        self._bus_capacity = 50
        self.set_capacity(bus_capacity)

        # State tracking during disconnects
        self.last_valid_count = 0
        self.last_valid_percentage = 0.0
        self.last_valid_status = OccupancyLevel.LOW

    @property
    def bus_capacity(self) -> int:
        return self._bus_capacity

    def set_capacity(self, capacity: int) -> None:
        """Sets and validates bus capacity."""
        if not isinstance(capacity, (int, float)):
            logger.warning(f"Invalid capacity type: {type(capacity)}. Defaulting to 50.")
            self._bus_capacity = 50
            return

        capacity = int(capacity)
        if capacity < 0:
            logger.warning(f"Negative capacity ({capacity}) supplied. Defaulting to 50.")
            self._bus_capacity = 50
        else:
            self._bus_capacity = capacity

    @staticmethod
    def classify_status(percentage: float) -> OccupancyLevel:
        """Classifies occupancy percentage into standard transit crowding bands."""
        if percentage < 50.0:
            return OccupancyLevel.LOW
        elif percentage < 75.0:
            return OccupancyLevel.MODERATE
        elif percentage < 95.0:
            return OccupancyLevel.HIGH
        else:
            return OccupancyLevel.FULL

    def calculate(
        self,
        current_count: int,
        camera_status: CameraStatus = CameraStatus.CONNECTED
    ) -> Tuple[float, OccupancyLevel, bool, Optional[str]]:
        """
        Calculates occupancy percentage and crowding status.
        Returns:
            Tuple[float, OccupancyLevel, bool, Optional[str]]:
                (percentage, status, is_overcrowded, error_message)
        """
        # Case 1: Camera Disconnection
        if camera_status in (CameraStatus.DISCONNECTED, CameraStatus.ERROR, CameraStatus.RECONNECTING):
            logger.warning(f"Camera state '{camera_status.value}': retaining last known occupancy.")
            return (
                self.last_valid_percentage,
                self.last_valid_status,
                self.last_valid_percentage > 100.0,
                f"Camera {camera_status.value} - reporting last cached telemetry"
            )

        # Case 2: Zero Capacity
        if self._bus_capacity == 0:
            logger.error("Bus capacity is configured to 0. Cannot compute percentage.")
            return (0.0, OccupancyLevel.UNKNOWN, False, "ZeroCapacityError: capacity cannot be 0")

        # Case 3: Missing / Negative Detections
        if current_count is None or current_count < 0:
            current_count = 0

        # Calculate exact percentage
        percentage = round((current_count / self._bus_capacity) * 100.0, 1)

        # Case 4: Overcrowding / Crush Load (>100%)
        is_overcrowded = percentage > 100.0

        status = self.classify_status(percentage)

        # Cache last valid reading
        self.last_valid_count = current_count
        self.last_valid_percentage = percentage
        self.last_valid_status = status

        err_msg = "Overcrowded - passenger volume exceeds legal seating limit!" if is_overcrowded else None
        return (percentage, status, is_overcrowded, err_msg)
