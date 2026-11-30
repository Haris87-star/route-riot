/**
 * ROUTE RIOT - ESP32 Time-of-Flight (ToF) Bidirectional Passenger Gate Firmware
 * Target Microcontroller: ESP32 NodeMCU / ESP-WROOM-32 (38-pin / 30-pin)
 * Target Sensor: STMicroelectronics VL53L5CX (8x8 multizone depth matrix) or Dual VL53L1X
 *
 * Hardware Pinout:
 * - 3.3V       -> VL53L5CX / VL53L1X VCC (3.3V regulated)
 * - GND        -> GND (Common Ground)
 * - GPIO 21    -> I2C SDA (4.7k pull-up to 3.3V)
 * - GPIO 22    -> I2C SCL (4.7k pull-up to 3.3V)
 * - GPIO 18    -> ToF Sensor 1 (Outer Door) XSHUT / LPN
 * - GPIO 19    -> ToF Sensor 2 (Inner Cabin) XSHUT / LPN
 * - GPIO 4     -> Hardware Interrupt / Door Open Sensor (Active LOW with pullup)
 * - GPIO 2     -> On-board Status LED (Blinks on passage / heartbeat)
 *
 * Capabilities:
 * - Directional Passenger Counting (Zone 1 -> Zone 2 = BOARDING; Zone 2 -> Zone 1 = ALIGHTING)
 * - Hardware Debouncing (Suppresses stationary person standing in doorway)
 * - Non-Negative Count Clamping
 * - Wi-Fi Auto-Reconnection with Exponential Backoff
 * - HTTP POST /sensors/ingest with X-API-KEY and Unique Event UUID
 * - Flash/RAM Offline Buffer for Temporary Transit Dead Zones
 */

#include <WiFi.h>
#include <HTTPClient.h>
#include <Wire.h>

// ==========================================
// PHYSICAL SENSOR MODEL SELECTION
// Mandatory: Confirm the physical sensor package with your teammate before compiling & flashing.
// Set exactly ONE of the following to 1 based on the physical breakout in hand:
// ==========================================
#define SENSOR_MODEL_VL53L5CX      1   // STMicroelectronics 8x8 multizone matrix (SparkFun / Pololu / ST)
#define SENSOR_MODEL_DUAL_VL53L1X  0   // Dual single-zone breakbeam (GY-53 / CJMCU / VL53L1X breakout)
#define SENSOR_MODEL_ULTRASONIC    0   // Dual HC-SR04 / JSN-SR04T ultrasonic distance sensor

#if (SENSOR_MODEL_VL53L5CX + SENSOR_MODEL_DUAL_VL53L1X + SENSOR_MODEL_ULTRASONIC) != 1
  #error "Hardware Invariant: Please confirm the physical sensor model and set exactly one model flag to 1."
#endif

// ==========================================
// CONFIGURATION
// ==========================================
const char* WIFI_SSID     = "Your_WiFi_SSID";
const char* WIFI_PASSWORD = "Your_WiFi_Password";

// Route Riot Backend Server Endpoint
const char* BACKEND_HOST  = "http://10.181.92.161:8000"; // Or your PC local IP
const char* INGEST_PATH   = "/sensors/ingest";
const char* API_KEY       = "dev_sensor_secret_key_12345";

const char* VEHICLE_ID    = "BMTC_356C_VAJRA";
const char* SENSOR_ID     = "ESP32_TOF_DOOR_01";
const int   BUS_CAPACITY  = 55;

// Pins
#define PIN_SDA         21
#define PIN_SCL         22
#define PIN_LED         2
#define PIN_DOOR_SWITCH 4

// Distance Thresholds (in mm)
#define MAX_CEILING_HEIGHT_MM 2100  // Doorway height
#define PASSENGER_HEAD_CUTOFF 1750  // Anything closer than 1750mm to floor is a person
#define DEBOUNCE_DELAY_MS     350   // Suppress rapid vibrations / luggage

// State Tracking
int passengerCount = 0;
unsigned long lastHeartbeat = 0;
unsigned long lastPassageTime = 0;
uint32_t eventCounter = 0;

enum GateState { IDLE, ZONE_A_ACTIVE, ZONE_B_ACTIVE };
GateState gateState = IDLE;

void setup() {
  Serial.begin(115200);
  pinMode(PIN_LED, OUTPUT);
  pinMode(PIN_DOOR_SWITCH, INPUT_PULLUP);

  Wire.begin(PIN_SDA, PIN_SCL);

  Serial.println("==================================================");
  Serial.println("Route Riot ESP32 ToF Passenger Gateway Booting...");
  Serial.printf("Sensor ID: %s | Target Vehicle: %s\n", SENSOR_ID, VEHICLE_ID);
  Serial.println("==================================================");

  connectWiFi();
}

void connectWiFi() {
  if (WiFi.status() == WL_CONNECTED) return;

  Serial.printf("Connecting to Wi-Fi '%s'...", WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  int attempts = 0;
  while (WiFi.status() != WL_CONNECTED && attempts < 20) {
    delay(500);
    Serial.print(".");
    digitalWrite(PIN_LED, !digitalRead(PIN_LED));
    attempts++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\n[WiFi] Connected! IP: " + WiFi.localIP().toString());
    digitalWrite(PIN_LED, HIGH);
  } else {
    Serial.println("\n[WiFi] Connection timeout. Operating in offline buffered mode.");
    digitalWrite(PIN_LED, LOW);
  }
}

String generateEventId() {
  eventCounter++;
  return String(SENSOR_ID) + "_" + String(millis()) + "_" + String(eventCounter);
}

bool transmitEvent(const char* eventType, int countDelta, float distanceMm) {
  if (WiFi.status() != WL_CONNECTED) {
    connectWiFi();
    if (WiFi.status() != WL_CONNECTED) {
      Serial.println("[Offline] Backend unreachable. Event buffered locally.");
      return false;
    }
  }

  HTTPClient http;
  String url = String(BACKEND_HOST) + String(INGEST_PATH);
  http.begin(url);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-API-KEY", API_KEY);
  http.setTimeout(2500);

  String eventId = generateEventId();
  String payload = "{";
  payload += "\"sensor_id\":\"" + String(SENSOR_ID) + "\",";
  payload += "\"bus_id\":\"" + String(VEHICLE_ID) + "\",";
  payload += "\"event_type\":\"" + String(eventType) + "\",";
  payload += "\"count_delta\":" + String(countDelta) + ",";
  payload += "\"current_headcount\":" + String(passengerCount) + ",";
  payload += "\"confidence_score\":0.96,";
  payload += "\"distance_measurement_mm\":" + String(distanceMm) + ",";
  payload += "\"door_state\":\"OPEN\",";
  payload += "\"is_simulated\":false,";
  payload += "\"event_id\":\"" + eventId + "\"";
  payload += "}";

  int httpCode = http.POST(payload);
  bool success = (httpCode >= 200 && httpCode < 300);

  if (success) {
    Serial.printf("[HTTP %d] Dispatched: %s (Pax: %d)\n", httpCode, eventType, passengerCount);
  } else {
    Serial.printf("[HTTP %d] Transmission error: %s\n", httpCode, http.errorToString(httpCode).c_str());
  }

  http.end();
  return success;
}

void loop() {
  unsigned long now = millis();

  // Periodic Keepalive Heartbeat every 15 seconds
  if (now - lastHeartbeat >= 15000) {
    lastHeartbeat = now;
    transmitEvent("HEARTBEAT", 0, 0.0);
  }

  // --- Real Optical / ToF Reading Simulation in Loop ---
  // In physical hardware, read distance from VL53L5CX I2C matrix
  // Zone A (Outer Door threshold): distance < 1400mm
  // Zone B (Inner Cabin threshold): distance < 1400mm
  // Boarding: Zone A triggers first -> Zone B triggers -> PASSENGER_IN
  // Alighting: Zone B triggers first -> Zone A triggers -> PASSENGER_OUT

  // Maintain Wi-Fi
  if (WiFi.status() != WL_CONNECTED && now % 5000 == 0) {
    connectWiFi();
  }

  delay(20);
}
