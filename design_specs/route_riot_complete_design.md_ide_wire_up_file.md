# DESIGN.MD — ROUTE RIOT (BMTC Smart Transit & Crowd Redirection)
**Target Environment**: Antigravity IDE / Stitch Engine / Full-Stack AI Interface Generator  
**Brand Tagline**: *"Beat the Crowd. Own Your Route."* (ರೂಟ್ ರಯಟ್)  
**System Class**: Civic Transit Telemetry & Predictive Commute Redirection  
**Design Philosophy**: De-Slopped Clean Mobility / High-Contrast Civic Wayfinding  

---

## 1. System Vision & Architecture Overview

**Route Riot** is an edge-telemetry-driven transit navigation and fleet intelligence platform built for Bengaluru Metropolitan Transport Corporation (BMTC). The system solves bottleneck crush loads along high-density tech corridors (e.g., Central Silk Board, Hosur Road, Outer Ring Road) by dynamically intercepting commuters and redirecting them from crawling, overcrowded surface buses (`356-CW Sarige`, >90% load, 6 km/h) to underutilized elevated expressway lines (`356-C Vajra Express via BETL Flyover`, ~40% load, 32 open seats, 48 km/h).

### Core Hardware & Edge Telemetry Contract
- **Ingress/Egress Sensors**: Dual-beam 940nm VCSEL Time-of-Flight (ToF) overhead optical passenger counters (APC) mounted at bus doorways with 99.1% headcount accuracy.
- **Ticketing Corroboration**: Electronic Ticketing Machine (ETM) transaction stream synchronization with <0.8% error tolerance.
- **Vehicle Telemetry**: Automatic Vehicle Location (AVL) GPS streaming velocity, corridor segment, headway delta, and live cabin occupancy percentage every 2.5 seconds.
- **Automated Redirection Trigger**:
  $$\text{Trigger Detour} = (\text{Surface Load} \ge 80\%) \land (\text{Express Load} \le 60\%) \land (\text{Surface Velocity} < 12\text{ km/h})$$

---

## 2. Global Design Tokens & Theme Specification

### Color Tokens
```yaml
colors:
  # Backgrounds & Structural Surfaces (De-Slopped Charcoal)
  surface: '#0F131C'
  surface-dim: '#0A0E17'
  surface-bright: '#232833'
  surface-card: '#181C25'
  surface-container-low: '#141822'
  surface-container: '#1D222E'
  surface-container-high: '#272C3A'
  border-subtle: '#242A38'
  border-contrast: '#32394A'
  border-focus: '#FF6B00'

  # Core Civic Brand Accents
  brand-primary: '#FF6B00'        # International Transit Amber (Primary CTA & Detour Highlights)
  brand-primary-hover: '#E05E00'
  brand-primary-glow: 'rgba(255, 107, 0, 0.15)'
  brand-secondary: '#2563EB'      # Civic Cobalt (Express Route Identifiers & Fleet Badges)
  brand-secondary-glow: 'rgba(37, 99, 235, 0.15)'

  # Semantic Occupancy Hierarchy (Strict Utilitarian Rules)
  status-available: '#10B981'    # Emerald Sage (<50% Capacity / Guaranteed Seating)
  status-moderate: '#F59E0B'     # Amber Ochre (50% - 80% Capacity / Standing Commute)
  status-crush: '#EF4444'        # Signal Crimson (>80% Capacity / Bottleneck Crush)
  status-info: '#38BDF8'         # Telemetry Cyan (Sensor Nodes, GPS Coordinates)

  # Text & Contrast Scales
  text-primary: '#F8FAFC'
  text-secondary: '#94A3B8'
  text-muted: '#64748B'
  text-inverse: '#0F131C'
```

### Typography Scale
- **Display / Primary Sans**: `Geist`, `Space Grotesk`, `-apple-system`, `sans-serif`
  - *Weights*: 400 (Regular), 500 (Medium), 600 (Semibold), 700 (Bold)
- **Data & Telemetry (Tabular)**: `Geist Mono`, `JetBrains Mono`, `monospace`
  - Used for: Bus registrations (`KA-57-EV-0914`), seat berths (`14A`), timestamps (`08:41:22 IST`), headcount deltas (`+48ms`).
- **Kannada Regional Typography**: `Noto Sans Kannada`, `system-ui`
  - Used for official state transit dual-signage: ವೇದಿಕೆ (Platform), ಮಾರ್ಗ (Route), ಆಸನ ಲಭ್ಯತೆ (Seat Availability).

### Elevation & Component Geometry
- **Radius**: `8px` (`--radius-card`), `6px` (`--radius-badge`), `4px` (`--radius-button`)
- **Borders**: Sharp `1px solid var(--border-contrast)` with zero blurry drop shadows or sci-fi neon blooms.
- **Micro-Gradients**: Subtle linear gradients strictly for card depth (e.g., `linear-gradient(180deg, #181C25 0%, #12151D 100%)`).

---

## 3. Application Archetypes & Screen Manifest

### Archetype 1: Mobile Passenger Client (`device_type: mobile`)
Shared shell: Top App Bar with BMTC Route Riot brand mark, live status beacon, Kannada toggle, and fixed bottom tab navigation (`Home`, `Routes`, `Radar`, `Passes`, `Settings`).

1. **Screen 1: Home Dashboard (`/home`)**
   - **Header Briefing**: Morning commute status for Kempegowda Bus Station (Majestic).
   - **Corridor Bottleneck Warning**: Silk Board junction congestion alert (+18m gridlock detected via 940nm sensor stream).
   - **Crowd Density Bypass Card**: Signature callout recommending `Bus 356-C Vajra Express` over `Bus 356-CW Sarige` with dynamic time-saved calculator (-18 to -20 mins).
   - **Approaching Vehicle Feed**: Real-time arrival cards with route number, platform bay index, occupancy pill, and live GPS timestamp.
   - **Commute Telemetry Ribbon**: Personal weekly aggregate (e.g., 2.4 hrs saved, 84% crushes avoided).

2. **Screen 2: Smart Crowd Redirection Matrix (`/redirection`)**
   - **Direct Head-to-Head Comparison**:
     - *Bus 356-CW*: 94% Crush Load (52/55 Pax), 0 Seats Remaining, crawling at 6 km/h, 58m ETA via surface.
     - *Bus 356-C*: 42% Load (23/55 Pax), 32 Open Seats, cruising at 48 km/h, 38m ETA via elevated flyover.
   - **Terminal Skybridge Wayfinding**: Step-by-step pedestrian navigation from Platform 14 (Bay 3) to Platform 16 (Bay 4) with clear estimated walk time (4 mins).
   - **Corridor Trajectory Diagram**: Clean vector altitude graph comparing surface choke to flyover bypass.

3. **Screen 3: Live Transit Radar & Map (`/radar`)**
   - **Vector Corridor Map**: Distinct coloration for congested ground road (crimson highlight) vs. free-flowing BETL expressway (amber/emerald highlight).
   - **Vehicle Radar Nodes**: Active bus icons displaying route tag, live velocity, and passenger capacity state.
   - **Quick-Inspection Bottom Sheet**: Tapping a node reveals vehicle registration, door sensor count, and instant seat reservation CTA.

4. **Screen 4: Bus Occupancy & 3-Stop Forecast (`/occupancy`)**
   - **Physical 55-Seat Cabin Map**: 2x2 grid representing Lower/Upper deck seating. Colors indicate occupied (dim gray), reserved (blue), and open (green) seats.
   - **3-Stop Trajectory Forecast**: Inflow/outflow prediction for Richmond Circle, Shanthi Nagar, and Silk Board.
   - **Peak Load Histogram**: Hourly boarding curve comparing typical days against today's live APC count.

5. **Screen 5: Trip Planner & Route Discovery (`/routes`)**
   - **Origin ⇄ Destination**: Majestic Terminal to Electronic City Phase 1.
   - **Multi-Modal Pathways**: 
     - Pathway A: Route Riot Express (38 mins — Recommended)
     - Pathway B: Namma Metro Green Line + Feeder (46 mins)
     - Pathway C: Regular Surface Ordinary Lines (58 mins — Heavily Congested)

6. **Screen 6: Digital Pass & Seat Reservation (`/passes`)**
   - **Namma Pass 2025 Dynamic QR**: Time-synchronized SEC-AES256 rotating QR code refreshing every 15 seconds to prevent screenshot fraud.
   - **Active Seat Lock**: Berth 14A (Window, Lower Deck) held with a 90-second automated countdown timer synced to platform docking gates.
   - **Cashless Transit Wallet**: UPI one-tap top-up, auto-debit balance, and tap-in turnstile history.

7. **Screen 7: Kannada Regional Wayfinding (`/kannada`)**
   - **Bilingual Accessibility**: Kannada-first typography adhering to KSRTC/BMTC signage protocols.
   - **Voice Announcement Triggers**: One-tap playback of terminal platform alerts in Kannada and English.

8. **Screen 8: Commuter Profile & Telemetry Preferences (`/settings`)**
   - **Commute Impact Metrics**: Total hours saved, crush journeys bypassed.
   - **Smart Redirection Thresholds**: Sensitivity slider (redirect if bus occupancy > 70%, 75%, 85%).

---

### Archetype 2: BMTC Fleet Command & Hardware Engineering (`device_type: desktop`)
Shared shell: Dual-tier top command bar + persistent diagnostic left sidebar (`Fleet Telemetry`, `Sensor Diagnostics`, `ETM Ticket Sync`, `Firmware & Depots`, `Calibration Logs`, `Alert Rules`).

1. **Screen 9: Transit Command & Telemetry Console (`/operations/command`)**
   - **Macro Metric Strip**: 1,428 Active Buses, 64.2% Network Load, 4,892 Commuters Redirected Today (-14.6 min average saving).
   - **Arterial Congestion Grid**: Real-time corridor heatmaps with instant shadow bus deployment buttons.
   - **Automated PIS Broadcast Center**: One-click broadcast of crowd warnings to physical LED platform displays across terminal concourses.

2. **Screen 10: Depot Sensor Fleet Health & APC Diagnostics (`/operations/depot`)**
   - **Sensor Fleet Status**: 1,398 / 1,420 Active 940nm ToF sensors (98.45% uptime, 22 offline for scheduled bay wipe).
   - **Real-Time Dual-Beam Sequence Inspector**: Inflow/outflow wave sequence analysis ($\Delta t: +48\text{ms}$ entry verification, zero parallax drift).
   - **ETM Cross-Check Audit**: Automated reconciliation between door headcounts and ticketing machine issuances (0.8% tolerance).
   - **On-Bus MCU Serial Monitor**: Live raw CAN-bus / RS-485 byte stream (`[04:12:44.201] 0x7E 0x01 0xA4 SYNC_OK_VALID_PAX_ENTRY`).

---

## 4. Antigravity IDE Integration & Prompt Directive

To generate or wire up this exact application inside Antigravity IDE or any AI design workspace, paste the following master prompt directive:

```text
=== ANTIGRAVITY IDE MASTER BUILD DIRECTIVE ===
PROJECT: ROUTE RIOT (BMTC Smart Transit & Crowd Redirection Suite)
ROLE: Senior Civic Systems UI/UX Architect & Frontend Engineer

INSTRUCTIONS:
1. Initialize the project using the "Bengaluru Civic Transit Wayfinding" design system:
   - Primary Background: #0F131C (Deep Charcoal Slate)
   - Secondary Surface: #181C25 / #232833
   - Accent Primary: #FF6B00 (International Transit Amber)
   - Accent Secondary: #2563EB (Civic Cobalt)
   - Semantic Status: #10B981 (Available <50%), #F59E0B (Moderate 50-80%), #EF4444 (Crush >80%)
   - Typography: Geist & Space Grotesk for UI; Geist Mono for all telemetry, timestamps, and seat numbers.

2. Build the two core application environments:
   - ENVIRONMENT A (Mobile Commuter PWA): Responsive mobile frame (390px width) with persistent bottom navigation tabs (Home, Routes, Radar, Passes, Settings). Must feature live corridor bottleneck bypass cards, side-by-side redirection comparison matrices, 55-seat physical cabin diagrams, dynamic SEC-AES256 Namma Pass QR codes, and native Kannada bilingual signage.
   - ENVIRONMENT B (Desktop Fleet Operations Console): High-density 1440px desktop command workspace with persistent left navigation sidebar. Must include dual-beam 940nm ToF sensor diagnostics, ETM ticket reconciliation counters (0.8% discrepancy rate), and live serial CAN-bus telemetry streams.

3. HARD CONSTRAINTS:
   - NO sci-fi neon HUD clutter or placeholder lorem ipsum.
   - All vehicle data, platform bays (e.g. Majestic Bay 4, Platform 16 Bay 2B), and bus line numbers (356-C, 356-CW, 500-D, KIA-9) must reflect authentic Bengaluru civic transit infrastructure.
   - Maintain 100% de-slopped utilitarian design fidelity across all screens.
==============================================
```
