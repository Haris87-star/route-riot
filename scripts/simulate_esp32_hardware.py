"""
Route Riot - Hardware ESP32 & ToF Sensor Simulation Client
Simulates physical Time-of-Flight (VL53L5CX) passenger passage events.
Transmits through the exact same backend ingestion pipeline at POST /sensors/simulate.
All packets are explicitly labelled with 'is_simulated: True' for complete academic transparency.
"""

import sys
import time
import uuid
import requests
from datetime import datetime, timezone

BACKEND_URL = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8000"
BUS_ID = sys.argv[2] if len(sys.argv) > 2 else "BMTC_356C_VAJRA"
SENSOR_ID = "SIMULATED_ESP32_TOF_01"


def send_sensor_event(event_type: str, delta: int, distance_mm: float = 1250.0, event_id: str = None):
    url = f"{BACKEND_URL}/sensors/simulate"
    if not event_id:
        event_id = f"SIM_{uuid.uuid4().hex[:12]}"

    payload = {
        "sensor_id": SENSOR_ID,
        "bus_id": BUS_ID,
        "event_type": event_type,
        "count_delta": delta,
        "confidence_score": 0.96,
        "distance_measurement_mm": distance_mm,
        "door_state": "OPEN",
        "is_simulated": True,
        "event_id": event_id,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "metadata": {
            "battery_mv": 3950,
            "rssi_dbm": -58,
            "temp_c": 31.4,
            "firmware": "v1.4.0-SIM"
        }
    }

    headers = {"Content-Type": "application/json"}
    admin_token = sys.argv[3] if len(sys.argv) > 3 else None
    if not admin_token:
        import os
        admin_token = os.getenv("ADMIN_TOKEN")
    if admin_token:
        headers["Authorization"] = f"Bearer {admin_token}"

    try:
        t0 = time.perf_counter()
        resp = requests.post(url, json=payload, headers=headers, timeout=3.0)
        ms = round((time.perf_counter() - t0) * 1000, 1)

        if resp.status_code == 200:
            data = resp.json()
            headcount = data.get("current_headcount", "--")
            pct = data.get("occupancy_percentage", "--")
            status = data.get("occupancy_status", "--")
            dup = data.get("status") == "duplicate_suppressed"
            dup_tag = " [DEBOUNCE FILTERED]" if dup else ""
            print(f"[{resp.status_code} OK] {event_type:<14} Delta: {delta:+d} -> Headcount: {headcount} ({pct}% {status}){dup_tag} | {ms}ms")
            return data
        else:
            print(f"[{resp.status_code} ERR] {resp.text}")
    except Exception as exc:
        print(f"[FAILED] Could not connect to {url}: {exc}")
    return None


def run_full_hardware_simulation():
    print("=" * 65)
    print(f"Route Riot - ESP32 ToF Hardware Gateway Simulation")
    print(f"Target Server:  {BACKEND_URL}")
    print(f"Target Bus:     {BUS_ID}")
    print(f"Sensor ID:      {SENSOR_ID} (is_simulated=True)")
    print("=" * 65)

    # 1. Heartbeat
    print("\n--- 1. Testing Device Heartbeat Registration ---")
    send_sensor_event("HEARTBEAT", 0)
    time.sleep(0.4)

    # 2. Boarding Passengers (PASSENGER_IN)
    print("\n--- 2. Testing Passenger Boarding (+3 passengers) ---")
    for i in range(3):
        send_sensor_event("PASSENGER_IN", 1, distance_mm=1180.0)
        time.sleep(0.5)

    # 3. Stationary Person Debounce Suppression Test
    print("\n--- 3. Testing Stationary Person Debounce (< 200ms rapid bounce) ---")
    dup_id = f"BOUNCE_{uuid.uuid4().hex[:8]}"
    send_sensor_event("PASSENGER_IN", 1, distance_mm=1150.0, event_id=dup_id)
    # Rapid bounce with same event_id
    send_sensor_event("PASSENGER_IN", 1, distance_mm=1150.0, event_id=dup_id)
    time.sleep(0.5)

    # 4. Alighting Passenger (PASSENGER_OUT)
    print("\n--- 4. Testing Passenger Alighting (-1 passenger) ---")
    send_sensor_event("PASSENGER_OUT", -1, distance_mm=1220.0)
    time.sleep(0.4)

    # 5. Non-Negative Passenger Count Clamping Test
    print("\n--- 5. Testing Non-Negative Headcount Clamping ---")
    for _ in range(5):
        send_sensor_event("PASSENGER_OUT", -1, distance_mm=1300.0)
        time.sleep(0.2)

    # 6. Final Status Probe
    print("\n--- 6. Verifying Hardware Status via GET /sensors/status ---")
    try:
        status_resp = requests.get(f"{BACKEND_URL}/sensors/status", timeout=2.0)
        if status_resp.status_code == 200:
            info = status_resp.json()
            print(f"Registered Sensors: {info.get('total_sensors')} | Online: {info.get('online_count')}")
            for s in info.get("sensors", []):
                print(f" - {s['sensor_id']} on {s['bus_id']}: {s['status']} (Simulated={s['is_simulated']}) | Headcount={s['current_headcount']} | Boardings={s['total_boardings']}, Alightings={s['total_alightings']}")
    except Exception as exc:
        print(f"Error fetching sensor status: {exc}")

    print("\nHardware simulation complete. All events processed through standard pipeline.")


if __name__ == "__main__":
    run_full_hardware_simulation()
