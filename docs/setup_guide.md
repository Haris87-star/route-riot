# Route Riot - Developer Setup & Networking Guide

This guide walks you through setting up your local environment, running individual modules, configuring local network (LAN) communication between an Android phone camera and laptop, and testing the end-to-end system.

---

## Section 1: System Prerequisites

Confirm that your workstation meets the following hardware and software requirements before beginning system configuration:

| Required Component | Specification and Details | System Purpose |
|---|---|---|
| Python Environment | Releases between `3.10` and `3.14` (64-bit runtime) | Executes the FastAPI application, computer vision pipeline, and XGBoost predictors |
| Git Tooling | Installed and accessible from your system PATH | Manages repository version control and automated test execution |
| Android Device | Physical mobile phone equipped with functional camera | Acts as an IP webcam sensor node capturing real-time passenger ingress |
| Wireless Local Network | Shared Wi-Fi access point or local phone hotspot | Transports video feeds and HTTP REST payloads across local machines |
| Flutter SDK | Release `3.29` or newer with Dart platform tools | Builds and runs the commuter application and fleet monitoring console |

---

## Section 2: Python Virtual Environment Setup

To preserve clean separation between modules and prevent dependency conflicts, we recommend maintaining dedicated virtual environments.

### Option A: Global Virtual Environment
From the project root (`route-riot`):

```bash
# Windows (PowerShell)
python -m venv .venv
.\.venv\Scripts\Activate.ps1

# Linux / macOS
python3 -m venv .venv
source .venv/bin/activate
```

Install backend dependencies:
```bash
pip install -r backend/requirements.txt
```

Install computer vision dependencies:
```bash
pip install -r computer_vision/requirements.txt
```

---

## Section 3: Local Area Network (LAN) Configuration

Streaming camera video between the mobile device and development workstation requires placing both endpoints onto the **same local subnet**, such as an existing home Wi-Fi network or a phone hotspot.

```
   ┌─────────────────────────────────────────────────────────────┐
   │                    Local Wi-Fi Router                       │
   │               (Subnet: 192.168.1.0/24)                      │
   └───────────────┬─────────────────────────────┬───────────────┘
                   │                             │
                   ▼                             ▼
       ┌────────────────────────┐    ┌────────────────────────┐
       │   Android Phone        │    │   Development Laptop   │
       │   IP: 192.168.1.105    │    │   IP: 192.168.1.150    │
       │                        │    │                        │
       │   [IP Webcam App]      │───►│   [YOLO26n + Tracker]  │
       │   Port 8080 (MJPEG)    │    │           │            │
       └────────────────────────┘    │           ▼ (POST)     │
                                     │   [FastAPI Backend]    │
                                     │   Port 8000            │
                                     └────────────────────────┘
```

### Step 1: Find Your Laptop's Local IP Address

- **Windows (PowerShell or CMD)**:
  ```powershell
  ipconfig
  ```
  Look for **IPv4 Address** under `Wireless LAN adapter Wi-Fi` (for instance `192.168.1.150`).

- **macOS / Linux**:
  ```bash
  ifconfig
  # or
  ip addr show
  ```
  Look for `inet` under `wlan0` or `en0` (for instance `192.168.1.150`).

### Step 2: Set Up IP Webcam on Android

- Step A: Download and install the **IP Webcam** utility on your Android smartphone.
- Step B: Join the same local Wi-Fi wireless subnet as your host development machine so that network packets route directly without internet traversal.
- Step C: Open the application:
  - Under **Video preferences**, select resolution (such as `1280x720` or `640x480` for higher frame rates).
  - Scroll to the bottom and tap **Start server**.
- Step D: The screen will display the stream URL, for example:
   ```text
   http://192.168.1.105:8080
   ```
   The direct MJPEG video stream URL is:
   ```text
   http://192.168.1.105:8080/video
   ```

### Step 3: Test Connection from Laptop

Before running the CV script, verify your laptop can reach the phone's video feed:
- Open a web browser on your laptop and navigate to: `http://192.168.1.105:8080`
- Or run cURL in terminal:
  ```bash
  curl -I http://192.168.1.105:8080/video
  ```
  If you get `HTTP/1.1 200 OK`, the connection is verified!

> **Firewall Note**: If connection attempts fail, verify that Windows Defender Firewall permits incoming connections on port 8000 and outgoing connections to port 8080 across private networks.

---

## Section 4: Backend Service Launch

The FastAPI backend coordinates real-time passenger counts, runs the XGBoost prediction pipeline, and exposes REST endpoints for commuter clients.

### Step 1: Configure Backend Environment
Copy the example configuration file to create your active backend environment file:
```bash
cd route-riot/backend
copy .env.example .env   # On Windows
# cp .env.example .env    # On Linux / macOS
```

### Step 2: Start the Backend Server
Always bind to `0.0.0.0` so external devices on the LAN can reach the API:
```bash
# From route-riot root:
uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
```

- **Swagger Documentation**: [http://localhost:8000/docs](http://localhost:8000/docs)
- **Health Check**: [http://localhost:8000/health](http://localhost:8000/health)
- **LAN Access (from Android phone)**: `http://192.168.1.150:8000/health`

### Step 3: Run Backend Test Suite
Run the pytest command within the repository root, verifying that all validation and repository tests pass cleanly:
```bash
python -m pytest backend/tests -v
```
All 22 unit, validation, and integration tests should pass without errors.

---

## Section 5: Computer Vision Edge Node Launch

The computer vision node processes real-time frames from your camera, detects passengers using YOLO26n, and tracks individual bounding boxes with ByteTrack.

### Step 1: Configure Vision Environment
Open the configuration file at `route-riot/computer_vision/.env` and update your connection parameters:

```ini
# Android Phone IP Camera stream URL
CAMERA_SOURCE=http://192.168.1.105:8080/video

# YOLO Model Configuration (Pre-downloaded YOLO26n)
YOLO_MODEL_PATH=yolo26n.pt
CONFIDENCE_THRESHOLD=0.45
IOU_THRESHOLD=0.45
INFERENCE_IMAGE_SIZE=640

# Bus Configuration
BUS_ID=RR_BUS_01
BUS_CAPACITY=50

# Tracking settings (ByteTrack)
TRACKER_CONFIG=bytetrack.yaml

# Backend Integration
API_URL=http://localhost:8000/occupancy
SEND_INTERVAL_SECONDS=2.0
```

### Step 2: Run the Vision Module
Launch the primary vision script to begin processing video frames and dispatching occupancy updates:
```bash
python computer_vision/main.py
```

Upon launching, a desktop visualization window opens displaying the live annotated stream, current passenger count, calculated vehicle occupancy percentage, runtime inference speed in frames per second, and asynchronous REST transmission status. Pressing **'q'** or the **Escape** key will gracefully close the camera window and terminate the tracking loop.

### Step 3: Run Computer Vision Test Suite
Execute the vision test suite to verify model initialization, passenger counting calculations, and network resilience without requiring an active hardware camera stream:
```bash
python computer_vision/tests/run_tests.py
```
This automated validation suite confirms that all 22 computer vision unit and integration tests pass cleanly.

---

## Section 6: End-to-End System Verification

Execute the following sequential verification workflow to confirm that camera inference updates the backend operational state across the network:

- Step 1: Start the FastAPI backend server in a terminal window:
  ```bash
  uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
  ```
- Step 2: Start the Computer Vision edge client in a second terminal:
  ```bash
  python computer_vision/main.py
  ```
- Step 3: Query the bus status endpoint from another terminal or browser window:
  ```bash
  curl -X GET http://localhost:8000/bus-status/RR_BUS_01
  ```
  You will receive the live operational state reflecting latest detections:
  ```json
  {
    "bus_id": "RR_BUS_01",
    "license_plate": "KA-01-EQ-9042",
    "capacity": 50,
    "passenger_count": 35,
    "occupancy_percentage": 70.0,
    "occupancy_status": "MODERATE",
    "is_overcrowded": false,
    "source": "YOLO_CAMERA",
    "bus_operational_status": "ACTIVE"
  }
  ```

---

## Section 7: Troubleshooting

The following reference table outlines typical setup issues and practical resolution steps:

| Observed Symptom | Underlying Cause | Recommended Engineering Resolution |
|---|---|---|
| `OpenCV: Cannot open camera stream` | Phone IP changed or IP Webcam not running | Check phone IP in IP Webcam app; verify URL in browser |
| `Connection refused: http://localhost:8000` | Backend is not running | Start backend with `uvicorn backend.app.main:app --host 0.0.0.0 --port 8000` |
| `Cannot reach laptop from phone browser` | Windows Firewall blocking port 8000 | Allow inbound port 8000 in Windows Defender Firewall |
| `YOLO inference slow (< 5 FPS)` | High camera stream resolution | Lower resolution in IP Webcam app to 640x480 or set `INFERENCE_IMAGE_SIZE=480` |
