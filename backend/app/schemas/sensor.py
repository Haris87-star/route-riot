"""
Route Riot - Hardware Sensor & Ingestion Data Schemas
Supports physical ESP32 ToF break-beam arrays, ultrasonic gates, and simulated hardware.
Strictly separates hardware sensor telemetry from optical YOLO camera streams.
"""

from datetime import datetime, timezone
from enum import Enum
from typing import Optional, Dict, Any, List
from pydantic import BaseModel, Field, field_validator


class SensorType(str, Enum):
    TOF_SENSOR = "TOF_SENSOR"          # Dual VL53L0X Time-of-Flight Array
    DUAL_VL53L0X = "DUAL_VL53L0X"      # Confirmed Dual VL53L0X Hardware Break-Beam
    IR_BREAKBEAM = "IR_BREAKBEAM"      # Dual IR Gate
    ULTRASONIC = "ULTRASONIC"          # Overhead Ultrasonic Transceiver
    LOAD_CELL = "LOAD_CELL"            # Suspension Strain Gauge
    SIMULATED_TOF = "SIMULATED_TOF"    # Explicitly labelled hardware simulation


class HardwareEvent(str, Enum):
    PASSENGER_IN = "PASSENGER_IN"      # Boarding passage (+1)
    PASSENGER_OUT = "PASSENGER_OUT"    # Alighting passage (-1)
    SNAPSHOT = "SNAPSHOT"              # Instantaneous headcount report
    HEARTBEAT = "HEARTBEAT"            # Status / keepalive probe


class SensorDataRequest(BaseModel):
    """
    Standard legacy sensor packet accepted at POST /sensor-data.
    Preserves 100% backward compatibility.
    """
    bus_id: str = Field(..., description="Target transit bus identifier")
    sensor_id: str = Field(..., description="Unique physical sensor MAC/identifier")
    source_type: str = Field(..., description="Sensor class: 'IR_BEAM', 'TOF_SENSOR', 'ULTRASONIC', 'LOAD_CELL'")
    distance_measurement: Optional[float] = Field(None, description="Measured distance in centimeters / mm, or None")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="ISO-8601 reading timestamp")
    device_status: str = Field(default="ACTIVE", description="Device operational state: 'ACTIVE', 'CALIBRATING', 'DEGRADED', 'OFFLINE'")

    @field_validator("bus_id", "sensor_id", "source_type")
    @classmethod
    def not_empty_string(cls, v: str) -> str:
        s = v.strip()
        if not s:
            raise ValueError("Field cannot be empty string")
        return s


class SensorDataResponse(BaseModel):
    status: str = "success"
    bus_id: str
    sensor_id: str
    source_type: str
    is_simulated: bool = False
    current_passenger_count: Optional[int] = None
    occupancy_percentage: Optional[float] = None
    acknowledged_at: datetime
    message: str = "Sensor telemetry acknowledged and recorded."


class ESP32SensorIngestRequest(BaseModel):
    """
    Production schema for physical or simulated ESP32 ToF gateways at POST /sensors/ingest.
    Supports direction detection (boarding vs alighting) and debounce deduplication.
    """
    sensor_id: str = Field(..., description="Unique hardware identifier (e.g., 'ESP32_TOF_DOOR1')")
    bus_id: str = Field(default="BMTC_356C_VAJRA", description="Associated transit vehicle")
    event_type: HardwareEvent = Field(default=HardwareEvent.PASSENGER_IN, description="PASSENGER_IN, PASSENGER_OUT, SNAPSHOT, HEARTBEAT")
    count_delta: int = Field(default=1, description="Passage delta (+1 for entry, -1 for exit, 0 for heartbeat)")
    current_headcount: Optional[int] = Field(None, ge=0, description="Absolute headcount if hardware maintains internal accumulator")
    confidence_score: float = Field(default=0.95, ge=0.0, le=1.0, description="Sensor measurement confidence")
    distance_measurement_mm: Optional[float] = Field(None, description="Raw ToF distance reading in millimeters")
    door_state: Optional[str] = Field("OPEN", description="Vehicle passenger door state: 'OPEN', 'CLOSED'")
    is_simulated: bool = Field(default=False, description="Flag indicating simulated vs physical hardware (mandatory transparency)")
    event_id: Optional[str] = Field(None, description="Unique client UUID for debounce & network retry deduplication")
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), description="UTC ISO-8601 timestamp")
    metadata: Dict[str, Any] = Field(default_factory=dict, description="Diagnostic attributes (battery_mv, rssi, temp_c)")


class SensorStatus(BaseModel):
    sensor_id: str
    bus_id: str
    sensor_type: str
    status: str                         # "ONLINE", "STANDBY", "OFFLINE"
    is_simulated: bool
    last_seen: datetime
    seconds_since_last_seen: float
    total_boardings: int
    total_alightings: int
    current_headcount: int
    last_event: Optional[Dict[str, Any]] = None


class HardwareStatusListResponse(BaseModel):
    timestamp: datetime
    total_sensors: int
    online_count: int
    physical_sensors_online: int = 0
    simulated_sensors_online: int = 0
    sensors: List[SensorStatus]
    reconciliation_policy: str = "CAMERA_PRIMARY_TOF_INCREMENTAL"
