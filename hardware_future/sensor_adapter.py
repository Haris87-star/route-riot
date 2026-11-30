"""
Route Riot - Hardware Future Sensor Adapter Interface
Stage 9: Independent sensor abstraction decoupling physical hardware from FastAPI & CV pipelines.
Supports source identification: YOLO_CAMERA, TOF_SENSOR, FUSED_SENSOR, SIMULATED_TOF.
"""

from abc import ABC, abstractmethod
from typing import Dict, Any, Optional
from datetime import datetime, timezone
from enum import Enum


class TelemetrySource(str, Enum):
    YOLO_CAMERA = "YOLO_CAMERA"
    TOF_SENSOR = "TOF_SENSOR"
    FUSED_SENSOR = "FUSED_SENSOR"
    SIMULATED_TOF = "SIMULATED_TOF"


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
        is_simulated: bool = False,
        raw_telemetry: Optional[Dict[str, Any]] = None,
        is_reliable: bool = True,
        status: str = "NORMAL",
    ):
        self.bus_id = bus_id
        self.source = source
        self.passenger_count = max(0, passenger_count)
        self.capacity = max(1, capacity)
        self.occupancy_percentage = round((self.passenger_count / self.capacity) * 100.0, 1)
        self.confidence = confidence
        self.timestamp = timestamp or datetime.now(timezone.utc)
        self.is_simulated = is_simulated
        self.is_reliable = is_reliable and (confidence > 0.0)
        self.status = "UNAVAILABLE" if self.confidence <= 1e-6 else status
        self.raw_telemetry = raw_telemetry or {}

    def to_fastapi_payload(self) -> Dict[str, Any]:
        """Formats into standard POST /occupancy JSON structure."""
        return {
            "bus_id": self.bus_id,
            "source": self.source.value,
            "passenger_count": self.passenger_count,
            "capacity": self.capacity,
            "occupancy_percentage": self.occupancy_percentage,
            "confidence": self.confidence,
            "is_reliable": self.is_reliable,
            "status": self.status,
            "is_simulated": self.is_simulated,
            "timestamp": self.timestamp.isoformat(),
            "raw_telemetry": self.raw_telemetry,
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
        pax_count = int(raw_payload.get("current_headcount", raw_payload.get("passenger_count", 0)))
        confidence = float(raw_payload.get("confidence_score", 0.95))
        is_sim = bool(raw_payload.get("is_simulated", False))

        return SensorReading(
            bus_id=bus_id,
            source=TelemetrySource.SIMULATED_TOF if is_sim else self.get_source_type(),
            passenger_count=pax_count,
            capacity=capacity,
            confidence=confidence,
            is_simulated=is_sim,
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
            confidence=float(raw_payload.get("confidence", 0.85)),
            is_simulated=False,
            raw_telemetry=raw_payload
        )


class FusedSensorFusionEngine:
    """
    Sensor fusion engine combining optical YOLO headcount with ToF depth confirmation.
    Resolves camera occlusion during dense crush loads using physical depth profiles.
    Includes zero-confidence division guard to prevent ZeroDivisionError.
    """

    @staticmethod
    def fuse(yolo_reading: SensorReading, tof_reading: SensorReading) -> SensorReading:
        w_yolo = max(0.0, float(yolo_reading.confidence))
        w_tof = max(0.0, float(tof_reading.confidence))
        total_w = w_yolo + w_tof

        if total_w <= 1e-6:
            # When both sensors report zero or near-zero confidence, data is unreliable and unavailable
            fused_count = 0
            fused_confidence = 0.0
            w_yolo_norm, w_tof_norm = 0.0, 0.0
            is_reliable = False
            telemetry_status = "UNAVAILABLE"
        else:
            fused_count = int(round((yolo_reading.passenger_count * w_yolo + tof_reading.passenger_count * w_tof) / total_w))
            fused_confidence = min(0.99, max(w_yolo, w_tof) + 0.05)
            w_yolo_norm, w_tof_norm = round(w_yolo / total_w, 2), round(w_tof / total_w, 2)
            is_reliable = True
            telemetry_status = "CRUSH" if (fused_count / max(1, yolo_reading.capacity)) >= 0.8 else "NORMAL"

        capacity = max(1, yolo_reading.capacity if yolo_reading.capacity > 1 else tof_reading.capacity)
        # Clamping to valid range [0, capacity]
        fused_count = max(0, min(fused_count, capacity))

        return SensorReading(
            bus_id=yolo_reading.bus_id,
            source=TelemetrySource.FUSED_SENSOR,
            passenger_count=fused_count,
            capacity=capacity,
            confidence=fused_confidence,
            is_simulated=bool(yolo_reading.is_simulated or tof_reading.is_simulated),
            is_reliable=is_reliable,
            status=telemetry_status,
            raw_telemetry={
                "yolo_count": yolo_reading.passenger_count,
                "tof_count": tof_reading.passenger_count,
                "fusion_weights": {"w_yolo": w_yolo_norm, "w_tof": w_tof_norm},
                "zero_confidence_fallback": total_w <= 1e-6,
                "is_reliable": is_reliable,
                "telemetry_status": telemetry_status,
            }
        )
