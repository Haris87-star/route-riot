---
name: Cybernetic Mobility Core
colors:
  surface: '#0b1323'
  surface-dim: '#0b1323'
  surface-bright: '#31394b'
  surface-container-lowest: '#060e1e'
  surface-container-low: '#141b2c'
  surface-container: '#181f30'
  surface-container-high: '#222a3b'
  surface-container-highest: '#2d3546'
  on-surface: '#dbe2f9'
  on-surface-variant: '#b9cacb'
  inverse-surface: '#dbe2f9'
  inverse-on-surface: '#293041'
  outline: '#849495'
  outline-variant: '#3b494b'
  surface-tint: '#00dbe9'
  primary: '#dbfcff'
  on-primary: '#00363a'
  primary-container: '#00f0ff'
  on-primary-container: '#006970'
  inverse-primary: '#006970'
  secondary: '#7dffa2'
  on-secondary: '#003918'
  secondary-container: '#05e777'
  on-secondary-container: '#00622e'
  tertiary: '#fff3f2'
  on-tertiary: '#68000a'
  tertiary-container: '#ffceca'
  on-tertiary-container: '#ba1b24'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#7df4ff'
  primary-fixed-dim: '#00dbe9'
  on-primary-fixed: '#002022'
  on-primary-fixed-variant: '#004f54'
  secondary-fixed: '#62ff96'
  secondary-fixed-dim: '#00e475'
  on-secondary-fixed: '#00210b'
  on-secondary-fixed-variant: '#005226'
  tertiary-fixed: '#ffdad7'
  tertiary-fixed-dim: '#ffb3ad'
  on-tertiary-fixed: '#410004'
  on-tertiary-fixed-variant: '#930013'
  background: '#0b1323'
  on-background: '#dbe2f9'
  surface-variant: '#2d3546'
typography:
  display-lg:
    fontFamily: Space Grotesk
    fontSize: 3rem
    fontWeight: '700'
    lineHeight: 3.5rem
    letterSpacing: -0.03em
  display-lg-mobile:
    fontFamily: Space Grotesk
    fontSize: 2.25rem
    fontWeight: '700'
    lineHeight: 2.75rem
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Space Grotesk
    fontSize: 2rem
    fontWeight: '600'
    lineHeight: 2.5rem
    letterSpacing: -0.02em
  headline-lg-mobile:
    fontFamily: Space Grotesk
    fontSize: 1.5rem
    fontWeight: '600'
    lineHeight: 2rem
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Space Grotesk
    fontSize: 1.25rem
    fontWeight: '600'
    lineHeight: 1.75rem
    letterSpacing: -0.01em
  telemetry-num:
    fontFamily: Space Grotesk
    fontSize: 1.75rem
    fontWeight: '700'
    lineHeight: 2rem
    letterSpacing: -0.01em
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 1.125rem
    fontWeight: '400'
    lineHeight: 1.75rem
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 1rem
    fontWeight: '400'
    lineHeight: 1.5rem
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 0.875rem
    fontWeight: '400'
    lineHeight: 1.25rem
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 0.75rem
    fontWeight: '600'
    lineHeight: 1rem
    letterSpacing: 0.04em
  label-xs:
    fontFamily: Plus Jakarta Sans
    fontSize: 0.625rem
    fontWeight: '700'
    lineHeight: 0.875rem
    letterSpacing: 0.08em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.25rem
  space-xl: 1.75rem
---

## Brand & Style

The design system establishes a high-precision, tactical, and intelligent urban mobility identity. Designed for commuters, municipal operations, and dynamic urban navigation, the interface feels like an advanced telemetry HUD refined into an ultra-clean consumer mobile experience. It bridges dense municipal transit data with real-time predictive machine intelligence.

### Aesthetic Foundation
- **Tactical Cyber-Minimalism & Frosted Depth:** Deep midnight tones layered with semi-translucent glass interfaces, razor-thin borders, and focused ambient light glows. Interfaces prioritize glanceable transit metrics over decorative clutter.
- **Instrument-Grade Hierarchy:** Telemetry metrics (occupancy percentages, arrival deltas, seat availability) are treated as first-class citizens using high-legibility geometric numerals and radiant signal indicators.
- **Dynamic Luminance:** Visual energy is strictly tied to real-time status. Vibrant neon cyan, emerald, amber, and coral accents emerge from a pitch navy void to guide commuter decisions with zero friction.

## Colors

The palette operates on a high-contrast dark spatial environment. Luminous spectral accents signal dynamic transit states against deep optical-grade dark foundations.

### Surface Tiers
- **Void Canvas (`#070B14`):** Base screen background; minimizes OLED power consumption and maximizes ambient contrast.
- **Surface Layer 1 (`#0E1626`):** Secondary regions, navigational bars, and static group backing.
- **Surface Elevated (`#162238`):** Cards, bottom sheets, and interactive operational panels.
- **Border Matrix (`#1E293B` to `#334155`):** Structural boundaries, divider strokes, and inactive track indicators.

### Kinetic Telemetry Accents
- **Primary Electric Cyan (`#00F0FF` / `#06B6D4`):** AI routes, primary CTAs, active route vectors, and focal state indicators.
- **Occupancy Emerald (`#00E676` / `#10B981`):** Low crowd density, guaranteed seating, and optimal transit alternatives.
- **Warning Amber (`#F59E0B`):** Moderate density, impending delays, and dynamic filling thresholds.
- **Critical Density Coral (`#EF4444`):** Crush load, route bypass recommendations, and real-time transit bottlenecks.
- **Data Neutral (`#94A3B8` / `#F8FAFC`):** Secondary metadata and high-clarity primary typography.

## Typography

The typographic hierarchy couples the structural, geometric presence of Space Grotesk for metrics and route identification with the ergonomic clarity of Plus Jakarta Sans for body content and navigational wayfinding.

- **Numerics & Route Telemetry:** Route codes (e.g., `500-D`, `V-335E`) and predictive timestamps leverage `Space Grotesk` with tabular figures enabled to prevent layout jitter during live tracking updates.
- **Labels & Micro-Indicators:** Set in `Plus Jakarta Sans` in medium and semi-bold weights with uppercase tracking (`letter-spacing: 0.04em - 0.08em`) to guarantee quick recognition under direct sunlight or movement.
- **Body & Legibility:** Standardized on 16px body sizes with generous line height to ensure readability on high-DPI mobile devices while walking or in motion.

## Layout & Spacing

The layout is built for native mobile ergonomics, emphasizing reachability within the lower two-thirds of the screen.

### Layout Mechanics
- **Grid Composition:** 4-column responsive grid on mobile viewports with `16px` gutters and `16px` outer margins. Tablet interfaces expand to an 8-column split-view layout separating live telemetry from topological transit maps.
- **Touch Ergonomics:** All primary interactive components maintain an active target area of at least 48px height. Primary route switches and filter rails use horizontal sliding carousels with magnetic snapping.
- **Bottom Navigation Anchor:** Critical functions (Live Radar, Route Planner, Crowd Prediction, Saved Commutes) are anchored within a floating glass pill 16px above the device safe area.

## Elevation & Depth

Visual hierarchy uses physical depth planes without opaque stacking, utilizing tinted frosted glass (blur: 16px–24px) combined with micro-line borders.

### Depth Architecture
- **Layer 0 (Canvas Base):** Solid `#070B14`. Hosts the dark vector map, topological paths, and vehicle nodes.
- **Layer 1 (Card Matrix):** Surface background `rgba(22, 34, 56, 0.7)` with `backdrop-filter: blur(16px)` and a uniform `1px` border of `rgba(51, 65, 85, 0.6)`.
- **Layer 2 (Interactive Floating Sheets & Modals):** Surface background `rgba(14, 22, 38, 0.88)` with `backdrop-filter: blur(24px)` and top-edge accent border illumination `linear-gradient(90deg, rgba(0,240,255,0.4), rgba(51,65,85,0.1))`.
- **Luminance Emission (Glow Tokens):** Interactive nodes and critical crowding alerts use soft ambient halos rather than drop shadows:
  - Cyan Pulse: `0 0 16px rgba(0, 240, 255, 0.25)`
  - Safe Route Green: `0 0 12px rgba(0, 230, 118, 0.2)`
  - Overcrowded Red: `0 0 16px rgba(239, 68, 68, 0.3)`

## Shapes

The geometric framework balances human-centered softness with architectural precision.

- **Primary Cards & Containers:** Fixed between `16px` and `20px` border radius, creating sleek, modern silhouettes that integrate with edge-to-edge mobile screens.
- **Interactive Action Pills & Badges:** Full-pill radiuses (`9999px`) used for telemetry chips, live filter toggles, transit status tags, and AI recommendation callouts.
- **Telemetry Progress Bars:** Track paths and occupancy meters feature rounded caps (`4px`–`6px`) to ensure organic motion during live percentage shifts.

## Components

### Buttons & Action Controls
- **Primary AI Directives (Hero CTA):** Background in high-luminance Cyan (`#00F0FF`) with dark midnight text (`#070B14`), bold geometric typography, and a subtle external neon blur. Used for rapid route selection and crowd diversion reroutes.
- **Secondary Actions:** Frosted midnight glass with `1px` border (`#334155`), cyan icon adornment, and high-contrast white text.
- **Ghost Actions:** Transparent fill with cyan or neutral-light text, reserved for clearing filters and dismissive route adjustments.

### Occupancy Telemetry Chips & Badges
- Compact pill-shaped containers with dynamic state coloration:
  - **Vacant / Seated Available:** `rgba(0, 230, 118, 0.12)` background, `#00E676` border and label, paired with a pulsing green micro-dot.
  - **Standing Moderate:** `rgba(245, 158, 11, 0.12)` background, `#F59E0B` border and label.
  - **Severe Congestion:** `rgba(239, 68, 68, 0.12)` background, `#EF4444` border and label, triggering automated alternate route prompts.

### Real-Time Bus & Route Cards
- Built using 18px rounded glass panels with internal auto-layouts.
- Left edge features a vertical colored strip reflecting live transit load.
- Displays bus route number in bold Space Grotesk, vehicle speed telemetry, countdown ETA, and an AI confidence score pill (e.g., `94% AI Accuracy`).
- Integrated segment progress line indicating seat status across upcoming bus stops.

### Input Fields & Search Bars
- Framed in `16px` rounded dark glass with an internal search icon in `#00F0FF`.
- Active focus state changes border to neon cyan with a subtle `0 0 12px rgba(0, 240, 255, 0.2)` glow.
- Quick-filter chips anchored directly below the input for rapid destination selection (e.g., "Metro Connect", "AC Buses Only", "Lowest Crowd").

### Redirection & Alert Banners
- AI reroute recommendations feature an angled directional icon, a comparative density bar (e.g., "Current Bus: 92% vs Alternative: 34%"), and a one-tap "Switch to Route" action button.