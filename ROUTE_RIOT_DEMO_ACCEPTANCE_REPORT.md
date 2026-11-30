# ROUTE RIOT — Standalone Demonstration Application Acceptance Report
**Project:** ROUTE RIOT — AI-Based Smart Bus Occupancy Prediction and Passenger Redirection System  
**Branch:** `demo/standalone-app` (Commit `9a85ad2`)  
**Target:** Final Academic Evaluation & Mentor Demonstration  
**Verification Date:** Monday, 30 November 2026  

---

## 1. Executive Summary & Verification Evidence

As commissioned, a third independent Android application named **Route Riot Demo** has been built and verified. It is specifically engineered for academic presentations, viva reviews, and live mentor walkthroughs, operating with **100% zero-backend and zero-network dependencies**.

### Three-Way Coexistence Verification
All three applications are independently compiled with distinct Application IDs, labels, and package namespaces. They can be installed and run concurrently on the same physical Android device without collision.

| Application | Package ID | App Label | Release APK | File Size | SHA-256 Hash |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Commuter** | `com.bmtc.routeriot.passenger` | Route Riot Commuter | `route_riot_commuter_release.apk` | 61.7 MB | `D1BCE25B5095DB65258DE71A53FB7FFAF861DA702C3071B60316532180A18425` |
| **Admin** | `com.bmtc.routeriot.admin` | Route Riot Admin | `route_riot_admin_release.apk` | 55.7 MB | `DB2B9A8323A752165D84FE45A06348C5EF193E5370FC7216906A56286234F9A2` |
| **Demo** | `com.bmtc.routeriot.demo` | Route Riot Demo | `route_riot_demo_release.apk` | 49.9 MB | `76CAEF9200C9117D6B367DE9617313026A17FBCEE6EFEBA0F8952A08F4189A58` |

---

## 2. Mandatory Protection Invariants

1. **Production Isolation**: Zero modifications were made to the FastAPI production backend, production database schemas, YOLO26n weights, XGBoost artifacts, or ESP32 firmware contracts.
2. **Git Branch Isolation**: All demo code resides strictly on dedicated branch `demo/standalone-app` (branched from commit `40ebd17` on `main`).
3. **Database Purity**: The Demo app never connects to or emits synthetic events to the real database or live hardware streams.

---

## 3. Standalone Demonstration Features

### Tab 0: Live Simulated Fleet Dashboard
- **Real-Time Simulation**: 4 active BMTC buses (`356-C`, `500-D`, `335-E`, `G-2`) animating autonomously along major Bengaluru corridors.
- **Dynamic Boarding/Alighting**: Realistic passenger count fluctuations, live speed indicators, and dynamic crowd occupancy badges (`LOW`, `MODERATE`, `HIGH`, `CRUSH`).
- **Automatic Redirection Alert Banner**: Triggers dynamically when any bus crosses the redirection threshold ($\ge 75\%$), highlighting the congested route and offering one-tap detour details.

### Tab 1: Journey Planner & Smart Redirection
- **Direct Side-by-Side Comparison**:
  - **Primary Route (Route 356-C)**: Ground corridor, 92% CRUSH crowd, 58 min travel time, ₹35 fare.
  - **Smart Detour (Route 356-CW Express Bypass)**: Elevated BETL flyover bypass, 38% LOW crowd, 36 min travel time (**saves 22 mins**), ₹45 fare.
- **Predictive Redirection Decision Matrix**: Explains the exact mathematical basis of redirection (occupancy delta, time differential, bottleneck bypass).

### Tab 2: Offline Vector Transit Radar
- **Zero-Tile Canvas**: Custom vector drawing using Flutter `CustomPainter`. Does not require Mapbox, Google Maps, OpenStreetMap, or internet connectivity.
- **Bengaluru Transit Hubs**: Renders Majestic, Hebbal, ITPL Tech Corridor, Central Silk Board, Electronic City, and Bannerghatta with arterial corridors.
- **Interactive Nodes**: Tap any bus marker to inspect live vehicle stats, license plates, speed, and real-time passenger loads.
- **Dynamic Flyover Bypass Graphic**: Automatically paints the dashed cyan express bypass when passenger redirection is active.

### Tab 3: Demo Scenario Control Center
- **4 Instant Scenarios**:
  1. *Normal Traffic*: Baseline smooth flow (30-48% occupancy, green status).
  2. *Peak Hour Congestion*: Rush-hour loads (68-72% occupancy, amber status).
  3. *Overcrowding Surge*: Severe surge (92-94% CRUSH load, red alert banner).
  4. *Redirection Active*: Dynamic bypass engaged with passenger diversion.
- **Threshold Slider**: Interactive slider (50% – 95%) allowing the presenter to demonstrate how changing occupancy policies triggers or suppresses passenger redirection.
- **Manual Stepper & Reset**: Single-step button (`Step Sim (+4s)`) and `Reset Demo` button to return to the clean baseline anytime.

### Universal Presentation Features
- **Persistent Header Banner**: High-visibility amber pill reading `DEMO MODE • ACADEMIC PRESENTATION (100% STANDALONE)`.
- **Bilingual English / Kannada (ಕನ್ನಡ)**: Instant header toggle translating all routes, headers, status badges, and academic notices.
- **Ethical Academic Disclosure**: Explicit footer notice disclosing that all displayed telemetries are modeled simulations for demonstration purposes.

---

## 4. Verification Evidence & Quality Assurance

### Flutter Analyzer
```
$ flutter analyze
Analyzing flutter_app...
No issues found! (ran in 2.5s)
```

### Full Automated Test Suite (20/20 Passed)
```
$ flutter test
00:00 +0: loading test/admin_app_test.dart
00:01 +10: RouteRiotAdminApp mounts and renders without null exceptions
00:01 +12: SavedRoutesScreen renders populated list with live fleet occupancy
00:02 +13: Route Riot Demo Standalone Application Tests Overcrowding scenario triggers Automatic Passenger Redirection banner
00:02 +19: Route Riot App boots and mounts successfully
00:02 +20: All tests passed!
```

---

## 5. Mentor Walkthrough / Viva Script

1. **Launch the Demo APK**: Open **Route Riot Demo** (`com.bmtc.routeriot.demo`).
2. **Highlight Offline Autonomy**: Show that the application functions with WiFi and Mobile Data turned off.
3. **Show Kannada Localization**: Tap the `ಕನ್ನಡ` button in the app bar to display bilingual UI.
4. **Demonstrate Normal State**: In Tab 0, show the 4 buses running at normal capacity (green/blue status).
5. **Open Offline Vector Radar**: In Tab 2, tap bus pins to show real-time coordinates and speed.
6. **Trigger Overcrowding Surge**:
   - Go to Tab 3 (Scenarios).
   - Tap **3. Overcrowding Surge**.
   - Notice the immediate update to Tab 0 showing the red `CRUSH OVERCROWDING DETECTED` banner.
7. **Demonstrate Redirection Benefit**:
   - Tap Tab 1 (Journey Planner).
   - Point out the 22-minute travel time savings and 54% crowd reduction achieved by redirecting passengers to `356-CW Express Bypass`.
8. **Reset**: Tap **Reset Demo** in the top bar to return to the clean baseline.
