# Route Riot — Passenger Mobile Application

Route Riot is a public transit passenger mobile application built with **Flutter 3**, **Material 3**, **Riverpod**, and **Dio**. It connects to the Route Riot FastAPI backend to provide live passenger occupancy, crowd forecasting based on 6-year BMTC machine learning models, and journey-compatible alternative corridor recommendations.

---

## 1. Visual Design & Theme

- **Palette**: Deep Navy (`#0A192F`), White canvas (`#FFFFFF` / `#F8FAFC`), Tech Blue accent (`#2563EB`).
- **Semantic Crowding Colors**:
  - Green (`#10B981`): Low crowd (< 50% capacity)
  - Amber (`#F59E0B`): Moderate crowd (50% – 75% capacity)
  - Red (`#EF4444`): High crowd (75% – 95% capacity)
  - Dark Red (`#B91C1C`): Full / Overcrowded (> 95% capacity)
- **Typography**: Inter (Google Fonts) with clean hierarchies, consistent 12-16px card radii, and subtle shadows.
- **Commuter Guarantee**: **100% Free Public Policy** — no paywalls, subscriptions, or passenger fees.

---

## 2. Complete Screen Inventory (11 Screens)

1. **Splash Screen (`/splash`)**: Route Riot branding, animated emblem, and background gateway initialization.
2. **Onboarding (`/onboarding`)**: 4-slide carousel explaining live occupancy, AI crowd prediction, smart travel decisions, and passenger-free access (with skip option).
3. **Home Dashboard (`/home`)**: Dynamic greeting, search trigger bar, live fleet load overview, corridor shortcuts (`335E`, `500D`, `KIA-8`, `365`), and active operating buses.
4. **Bus & Corridor Search (`/search`)**: Real-time filtering by bus number, route code, origin, or destination, with clear `[DEMO DATA]` provenance labeling when backend is offline.
5. **Live Occupancy (`/occupancy/:busId`)**: Detailed real-time bus view, passenger headcount vs. legal capacity, edge sensor source (`YOLO_CAMERA`), and explicit **Stale Feed Warning** if updates stop for > 5 minutes.
6. **Crowd Prediction (`/prediction`)**: Projected demand in 1h, 2h, 4h, 6h, or 12h, hourly forecast timeline, commuter advice, and calibrated model confidence (88%).
7. **Alternative Routes (`/alternatives/:routeCode`)**: Recommends less crowded options **strictly filtered for journey compatibility** (never suggests a bus solely because it is emptier).
8. **Route Itinerary (`/routes/:routeId`)**: Sequential stop timeline (Origin $\to$ Intermediate Stops $\to$ Destination Terminal) and active buses running on that line.
9. **Analytics (`/analytics`)**: Interactive FL Chart visualizations (pie chart for live fleet crowd distribution and line chart for diurnal commute curves), clearly distinguishing live feeds from historical BMTC models.
10. **Settings (`/settings`)**: Theme mode toggle (Light/Dark), live backend gateway host configuration with instant test ping, and privacy policy.
11. **About (`/about`)**: Architectural overview covering Edge Computer Vision (YOLO26n + ByteTrack), 6-Year Historical ML (XGBoost), and civic open transit principles.

---

## 3. Network Architecture & Backend Connection

The Flutter application connects to the existing Route Riot FastAPI backend:

```
   ┌─────────────────────────────────────────────────────────────┐
   │                    Local Area Network                       │
   └───────────────┬─────────────────────────────┬───────────────┘
                   │                             │
                   ▼                             ▼
       ┌────────────────────────┐    ┌────────────────────────┐
       │   Android Phone /      │    │   FastAPI Backend      │
       │   Emulator (Flutter)   │───►│   Port 8000            │
       │                        │    │                        │
       │   [Dio Client]         │    │   /health              │
       │   Configurable BaseUrl │    │   /bus-status          │
       │                        │    │   /predict             │
       │   Default:             │    │   /routes              │
       │   10.0.2.2:8000 (Emu)  │    │   /analytics/summary   │
       │   192.168.1.x:8000(LAN)│    │                        │
       └────────────────────────┘    └────────────────────────┘
```

### Configurable Base URLs
- **Android Emulator**: `http://10.0.2.2:8000` (maps to host localhost)
- **Physical Android Device over Wi-Fi**: `http://<your-laptop-lan-ip>:8000` (e.g. `http://192.168.1.150:8000`)
- **iOS Simulator / Chrome Web**: `http://localhost:8000`

> Commuters and developers can dynamically edit and test the backend host directly inside the **Settings Screen** without rebuilding the app.

---

## 4. Setup & Execution Instructions

### Prerequisites
- Flutter SDK (v3.0.0 or higher)
- Dart SDK (v3.0.0 or higher)
- Android Studio / Android SDK (for Android builds) or Google Chrome (for web testing)

### Step 1: Install Dependencies
From the `flutter_app` directory:
```bash
cd route-riot/flutter_app
flutter pub get
```

### Step 2: Ensure FastAPI Backend is Running
In a separate terminal, launch the backend:
```bash
cd route-riot
uvicorn backend.app.main:app --reload --host 0.0.0.0 --port 8000
```

### Step 3: Run the Application

- **On Android Emulator**:
  ```bash
  flutter run
  ```
- **On Google Chrome (Web)**:
  ```bash
  flutter run -d chrome
  ```
- **On Connected Physical Android Phone**:
  ```bash
  flutter run -d <device_id>
  ```
  *(Remember to update the API gateway in Settings to your laptop's LAN IP: e.g. `http://192.168.1.150:8000`)*

### Step 4: Run Flutter Widget Tests
```bash
flutter test
```
