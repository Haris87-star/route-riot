/**
 * ROUTE RIOT - ESP32 Hardware Secrets Template
 * Copy this file to 'secrets.h' and fill in your actual network & gateway credentials.
 * 'secrets.h' is gitignored to prevent accidental credential leakage.
 */

#ifndef ROUTE_RIOT_SECRETS_H
#define ROUTE_RIOT_SECRETS_H

// ============================================================================
// 1. WI-FI CREDENTIALS
// ============================================================================
// Set to your mobile hotspot or bench Wi-Fi credentials for hardware testing
#define SECRET_WIFI_SSID     "ROUTE_RIOT_HOTSPOT"
#define SECRET_WIFI_PASSWORD "RouteRiot2026!"

// ============================================================================
// 2. BACKEND GATEWAY CONFIGURATION
// ============================================================================
// URL of your FastAPI backend host (use your workstation's Wi-Fi IP address or LAN domain)
#define SECRET_BACKEND_HOST  "http://10.171.237.225:8000"
#define SECRET_INGEST_PATH   "/sensors/ingest"

// Sensor Ingestion Authentication Secret (matches SENSOR_API_KEY on the backend)
#define SECRET_SENSOR_API_KEY "ROUTE_RIOT_ESP32_SECRET_KEY_2026"

// ============================================================================
// 3. VEHICLE & HARDWARE IDENTIFIERS
// ============================================================================
#define SECRET_VEHICLE_ID    "BMTC_356C_VAJRA"
#define SECRET_SENSOR_ID     "ESP32_TOF_DOOR_01"

#endif // ROUTE_RIOT_SECRETS_H
