# Route Riot - Camera-Based Passenger Detection & Counting Module

This module provides real-time passenger detection, multi-object tracking, dual-method passenger counting, and vehicle occupancy monitoring using **Ultralytics YOLO11n**, **OpenCV**, and an **Android Phone IP Camera stream**.

---

## 1. Architectural Highlights

- **Android IP Camera Ingestion**: Thread-buffered `StreamManager` eliminates network latency over Wi-Fi, featuring automatic reconnection and health tracking.
- **YOLO11 Person Detection**: Pretrained `yolo11n.pt` strictly filtered for the `person` class (COCO ID: 0).
- **Multi-Object Tracking**: Stable track IDs across frames with trajectory trail mapping and occlusion tolerance.
- **Dual-Method Passenger Counting**:
  - **Method A (Instantaneous)**: Immediate headcount of passengers visible in the active frame.
  - **Method B (Tracking-Based Line Gate)**: Directional line-crossing counting (`IN` vs `OUT`). Detections of the same person across frames are never double-counted, and stationary passengers do not trigger false entries.
- **Occupancy Engine**: Computes capacity percentage, classifies crowd levels (`LOW`, `MODERATE`, `HIGH`, `FULL`), and safely handles edge cases (zero capacity, crush loads >100%, camera drops).
- **Desktop HUD Overlay**: Real-time monitoring window displaying bounding boxes, track IDs, connection status, occupancy progress bar, and processing FPS.
- **FastAPI-Ready Telemetry**: Formulates structured `DetectionResult` payloads ready for REST ingestion.

---

## 2. Model Licensing & Dependencies

- **Ultralytics YOLO11**: Licensed under the **AGPL-3.0 License** for open-source and academic use. For proprietary commercial distribution without open-sourcing client code, obtain an Enterprise license from [Ultralytics](https://ultralytics.com/license).
- **COCO Dataset**: YOLO11n weights were pretrained on the Microsoft COCO dataset (Creative Commons Attribution 4.0).
- **Dependencies**:
  - `opencv-python-headless` (or standard `opencv-python`): BSD License
  - `ultralytics` >= 8.2.0: AGPL-3.0
  - `torch` & `torchvision`: BSD-style License
  - `pydantic` >= 2.8.0: MIT License
  - `pyyaml`: MIT License

---

## 3. Step-by-Step Android Phone IP Camera Setup

Follow these steps to turn any Android smartphone into a high-definition wireless edge transit camera:

### Step 1: Install an IP Camera App on Android
Download one of the following free apps from Google Play Store:
- **Recommended**: **"IP Webcam"** by Pavel Khlebovich
- **Alternative**: **"DroidCam"** or **"IP Camera"**

### Step 2: Connect Phone & Computer to the Same Network
Ensure your Android phone and development PC are connected to the **same Wi-Fi network** (or connect via USB Tethering / Wi-Fi Hotspot).

### Step 3: Configure IP Webcam Settings
Open **IP Webcam** on your phone:
1. Tap **Video preferences**:
   - **Main camera**: Select **Back** camera (gives better focal range).
   - **Video resolution**: Choose **1280x720** (optimal balance of sharpness and low Wi-Fi latency).
   - **Quality**: Set to **50% - 70%** (prevents Wi-Fi packet drops).
   - **FPS limit**: Set to **30**.
2. Scroll to the very bottom and tap **Start server**.
3. Note the IP address displayed at the bottom of the phone screen:
   ```text
   http://192.168.1.150:8080
   ```
   The video stream URL is:
   ```text
   http://192.168.1.150:8080/video
   ```

---

## 4. Running the Passenger Detection Module

You can pass the stream URL through command-line arguments, environment variables, or the configuration file.

### Option A: Command-Line Argument (Fastest)
```bash
# From route-riot/computer_vision
python main.py --camera-url "http://192.168.1.150:8080/video"
```

### Option B: Environment Variable
```powershell
# Windows PowerShell
$env:ROUTE_RIOT_CAMERA_URL = "http://192.168.1.150:8080/video"
python main.py
```
```bash
# Linux / macOS
export ROUTE_RIOT_CAMERA_URL="http://192.168.1.150:8080/video"
python main.py
```

### Option C: Configuration File (`config/config.yaml`)
Edit `computer_vision/config/config.yaml`:
```yaml
video_source:
  source_path: "http://192.168.1.150:8080/video"
```
Then run:
```bash
python main.py
```

---

## 5. Alternative Video Sources

- **Built-in USB Webcam**:
  ```bash
  python main.py --camera-url 0
  ```
- **RTSP Network Stream**:
  ```bash
  python main.py --camera-url "rtsp://admin:password@192.168.1.200:554/live"
  ```
- **Recorded Video File**:
  ```bash
  python main.py --camera-url "test_bus_footage.mp4"
  ```
- **Headless Mode** (no GUI window, for server execution):
  ```bash
  python main.py --camera-url "http://192.168.1.150:8080/video" --headless
  ```

---

## 6. Command-Line Options Reference

| Argument | Shorthand | Default | Description |
| :--- | :--- | :--- | :--- |
| `--camera-url` | `-c` | `"0"` / config.yaml | Video source URL, RTSP link, or webcam index |
| `--bus-id` | | `"BUS-8042"` | Fleet vehicle identifier |
| `--bus-capacity` | | `50` | Maximum legal passenger seating/standing capacity |
| `--model` | `-m` | `"yolo11n.pt"` | Ultralytics model weights |
| `--conf` | | `0.45` | Person detection confidence cutoff ($0.0 - 1.0$) |
| `--device` | | `"cpu"` | Compute device: `'cpu'`, `'cuda'`, or `'mps'` |
| `--line` | | `"150,360,1130,360"` | Virtual counting line coordinates: `x1,y1,x2,y2` |
| `--headless` | | `False` | Run without opening the desktop GUI window |
| `--check-env` | | | Perform pre-flight configuration check and exit |

---

## 7. Interactive Desktop Window Controls

While the monitoring window is active, use these keyboard shortcuts:
- **`Q`** or **`ESC`**: Quit the monitoring pipeline safely and release camera handles.
- **`R`**: Reset passenger counters and track histories.
- **`L`**: Toggle virtual counting line on/off.
- **`H`**: Toggle telemetry HUD dashboard on/off.

---

## 8. Occupancy Classification Bands

$$\text{occupancy\_percentage} = \left(\frac{\text{current\_count}}{\text{bus\_capacity}}\right) \times 100$$

| Percentage | Crowding Status | HUD Badge Color | Commuter Guidance |
| :--- | :--- | :--- | :--- |
| $< 50.0\%$ | `LOW` | **Emerald Green** | Plenty of seating available |
| $50.0\% - 74.9\%$ | `MODERATE` | **Amber** | Most seats occupied |
| $75.0\% - 94.9\%$ | `HIGH` | **Orange** | Standing room only |
| $\ge 95.0\%$ | `FULL` | **Crimson Red** | Crush load / Overcrowded |

---

## 9. Running the Automated Test Suite

A complete test suite verifies detection edge cases, line crossing math, occupancy edge conditions, and camera error handling:

```bash
# From route-riot/
python computer_vision/tests/run_tests.py
```

Tested scenarios include:
- Zero people visible (clean background rejection)
- Single person & multiple people detection
- Stationary person visible across frames (zero false entries)
- Same person across multiple frames (stable track ID persistence)
- Line crossing intersection math (IN = entered +1, OUT = exited +1)
- Zero capacity protection (ZeroDivisionError avoidance)
- Crush loads exceeding 100% capacity
- Camera disconnection & automatic state retention
- Corrupt/invalid model weights path error reporting
