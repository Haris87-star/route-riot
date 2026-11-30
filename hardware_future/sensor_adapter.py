"""
Route Riot - Hardware Future Sensor Adapter Interface
Stage 9: Independent sensor abstraction decoupling physical hardware from FastAPI & CV pipelines.
Supports source identification: YOLO_CAMERA, TOF_SENSOR, FUSED_SENSOR.
"""

from abc import ABC, abstractmethod
from typing import Dict, Any, Optional
from datetime import datetime, timezone
from enum import Enum


class TelemetrySource(str, Enum):
    YOLO_CAMERA = "YOLO_CAMERA"
    TOF_SENSOR = "TOF_SENSOR"
    FUSED_SENSOR = "FUSED_SENSOR"


class SensorReading:
    """Unified telemetry packet returned by any sensor adapter."""
    def __init__(
        self,
        bus_id: str,
        source: TelemetrySource,
        passenger_count: int,
        capacity: int,
        confidence: float,
        timestamp: Optional[datetime] = None,
        raw_telemetry: Optional[Dict[str, Any]] = None
    ):
        self.bus_id = bus_id
        self.source = source
        self.passenger_count = passenger_count
        self.capacity = capacity
        self.occupancy_percentage = round((passenger_count / max(1, capacity)) * 100.0, 1)
        self.confidence = confidence
        self.timestamp = timestamp or datetime.now(timezone.utc)
        self.raw_telemetry = raw_telemetry or {}

    def to_fastapi_payload(self) -> Dict[str, Any]:
        """Formats into standard POST /occupancy JSON structure."""
        return {
            "bus_id": self.bus_id,
            "source": self.source.value,
            "passenger_count": self.passenger_count,
            "capacity": self.capacity,
            "occupancy_percentage": self.occupancy_percentage,
            "timestamp": self.timestamp.isoformat()
        }


class BaseSensorAdapter(ABC):
    """Abstract interface that all physical and optical sensor gateways must implement."""

    @abstractmethod
    def parse_packet(self, raw_payload: Dict[str, Any]) -> SensorReading:
        """Parses incoming device telemetry into unified SensorReading."""
        pass

    @abstractmethod
    def get_source_type(self) -> TelemetrySource:
        """Returns the hardware/optical classification tag."""
        pass


class ToFSensorAdapter(BaseSensorAdapter):
    """
    Adapter for downward-facing VL53L5CX Time-of-Flight 8x8 distance matrix connected to ESP32.
    Decodes depth threshold interruptions into passenger boarding/alighting deltas.
    """

    def get_source_type(self) -> TelemetrySource:
        return TelemetrySource.TOF_SENSOR

    def parse_packet(self, raw_payload: Dict[str, Any]) -> SensorReading:
        bus_id = str(raw_payload.get("bus_id", "RR_BUS_UNKNOWN"))
        capacity = int(raw_payload.get("capacity", 50))
        # Headcount tracked by ESP32 accumulator
        pax_count = int(raw_payload.get("passenger_count", raw_payload.get("headcount", 0)))
        confidence = float(raw_payload.get("confidence_score", 0.90))

        return SensorReading(
            bus_id=bus_id,
            source=self.get_source_type(),
            passenger_count=max(0, pax_count),
            capacity=capacity,
            confidence=confidence,
            raw_telemetry=raw_payload
        )


class YoloCameraAdapter(BaseSensorAdapter):
    """Adapter for optical edge cameras running YOLO person detection."""

    def get_source_type(self) -> TelemetrySource:
        return TelemetrySource.YOLO_CAMERA

    def parse_packet(self, raw_payload: Dict[str, Any]) -> SensorReading:
        return SensorReading(
            bus_id=str(raw_payload.get("bus_id", "RR_BUS_01")),
            source=self.get_source_type(),
            passenger_count=int(raw_payload.get("passenger_count", 0)),
            capacity=int(raw_payload.get("capacity", 50)),
            confidence=float(raw_payload.get("confidence", 0.92)),
            raw_telemetry=raw_payload
        )


class FusedSensorFusionEngine:
    """
    Sensor fusion engine combining optical YOLO headcount with ToF depth confirmation.
    Resolves camera occlusion during dense crush loads using physical depth profiles.
    """

    @staticmethod
    def fuse(yolo_reading: SensorReading, tof_reading: SensorReading) -> SensorReading:
        # Weighted fusion: When camera confidence drops (<0.7), weight ToF higher
        w_yolo = yolo_reading.confidence
        w_tof = tof_reading.confidence
        total_w = w_yolo + w_tof

        fused_count = int(round((yolo_reading.passenger_count * w_yolo + tof_reading.passenger_count * w_tof) / total_w))

        return SensorReading(
            bus_id=yolo_reading.bus_id,
            source=TelemetrySource.FUSED_SENSOR,
            passenger_count=fused_count,
            capacity=yolo_reading.capacity,
            confidence=min(0.99, max(w_yolo, w_tof) + 0.05),
            raw_telemetry={
                "yolo_count": yolo_reading.passenger_count,
                "tof_count": tof_reading.passenger_count,
                "fusion_weights": {"w_yolo": round(w_yolo, 2), "w_tof": round(w_tof, 2)}
            }
        )
