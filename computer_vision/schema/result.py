"""
Route Riot - Structured Detection Results Schema
Provides standardized telemetry schemas ready for FastAPI ingestion.
"""

from datetime import datetime, timezone
from enum import Enum
from typing import List, Optional, Tuple, Dict, Any
from pydantic import BaseModel, Field


class CameraStatus(str, Enum):
    CONNECTED = "CONNECTED"
    CONNECTING = "CONNECTING"
    RECONNECTING = "RECONNECTING"
    DISCONNECTED = "DISCONNECTED"
    ERROR = "ERROR"


class OccupancyLevel(str, Enum):
    LOW = "LOW"             # < 50%
    MODERATE = "MODERATE"   # 50% - 75%
    HIGH = "HIGH"           # 75% - 95%
    FULL = "FULL"           # >= 95% (Crush load)
    UNKNOWN = "UNKNOWN"


class PersonDetection(BaseModel):
    bbox: Tuple[int, int, int, int] = Field(..., description="[x1, y1, x2, y2] bounding box")
    confidence: float = Field(..., ge=0.0, le=1.0, description="Confidence score")
    track_id: Optional[int] = Field(None, description="Persistent tracking ID")
    centroid: Tuple[int, int] = Field(..., description="(cx, cy) center point")


class DetectionResult(BaseModel):
    # Bus Metadata
    bus_id: str = Field(..., description="Transit fleet vehicle identifier")
    source_type: str = Field(default="ip_camera", description="'ip_camera', 'webcam', 'video_file', 'synthetic'")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="UTC timestamp")

    # Passenger Counts (Both counting methods)
    instantaneous_passenger_count: int = Field(..., ge=0, description="Detections in current frame")
    net_tracked_passenger_count: int = Field(default=0, ge=0, description="Net count from tracking (entered - exited)")
    entered_count: int = Field(default=0, ge=0, description="Total passengers entered via counting line")
    exited_count: int = Field(default=0, ge=0, description="Total passengers exited via counting line")

    # Occupancy Metrics
    bus_capacity: int = Field(..., ge=0, description="Configured maximum capacity")
    occupancy_percentage: float = Field(..., description="Calculated capacity percentage")
    occupancy_status: OccupancyLevel = Field(default=OccupancyLevel.LOW, description="Semantic crowd level")
    is_overcrowded: bool = Field(default=False, description="True if occupancy exceeds 100%")

    # Stream & Health Status
    camera_status: CameraStatus = Field(default=CameraStatus.CONNECTED, description="Video stream connectivity")
    processing_status: str = Field(default="OK", description="'OK', 'DEGRADED', 'DISCONNECTED', 'ERROR'")
    fps: float = Field(default=0.0, description="Inference processing frames per second")
    error_message: Optional[str] = Field(None, description="Diagnostic error details if any")

    # Active Detections
    active_track_ids: List[int] = Field(default_factory=list, description="List of track IDs currently in frame")
    detections: List[PersonDetection] = Field(default_factory=list, description="Active person detections")

    def to_ingest_payload(self) -> Dict[str, Any]:
        """Formats result into a payload directly compatible with FastAPI /api/v1/sensors/ingest."""
        return {
            "sensor_id": f"CAM-{self.bus_id}",
            "vehicle_id": 1,  # Correlated by backend
            "event_type": "OCCUPANCY_SNAPSHOT",
            "count_delta": 0,
            "current_passenger_count": self.instantaneous_passenger_count,
            "confidence_score": 0.95,
            "metadata": {
                "bus_id": self.bus_id,
                "net_tracked_count": self.net_tracked_passenger_count,
                "entered_count": self.entered_count,
                "exited_count": self.exited_count,
                "occupancy_percentage": self.occupancy_percentage,
                "occupancy_status": self.occupancy_status.value,
                "fps": self.fps,
                "active_track_ids": self.active_track_ids,
            },
            "timestamp": self.timestamp.isoformat(),
        }
