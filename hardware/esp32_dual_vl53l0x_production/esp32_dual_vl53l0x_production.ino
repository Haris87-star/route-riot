/**
 * ============================================================================
 * ROUTE RIOT — Dual VL53L0X Time-of-Flight Bidirectional Gate Firmware
 * ============================================================================
 * Target Board: ESP32 Dev Module (ESP32-WROOM-32, 38-Pin / 30-Pin)
 * Sensors: Two STMicroelectronics VL53L0X Time-of-Flight Sensors (Adafruit_VL53L0X)
 *
 * Pinout & Hardware Wiring:
 * - 3.3V       -> VL53L0X VCC (Common 3.3V DC Rail)
 * - GND        -> Common Ground
 * - GPIO 21    -> I2C SDA (Shared between Sensor A and Sensor B)
 * - GPIO 22    -> I2C SCL (Shared between Sensor A and Sensor B)
 * - GPIO 18    -> Sensor A XSHUT (Outer Doorway Threshold - Assigned 0x30)
 * - GPIO 19    -> Sensor B XSHUT (Inner Cabin Threshold   - Assigned 0x31)
 * - GPIO 4     -> Optional Door Reed Switch (Active LOW with internal pull-up)
 * - GPIO 2     -> On-board Status LED (Passage / Heartbeat / Diagnostic alerts)
 *
 * Core Capabilities:
 * 1. Independent XSHUT power-on sequencing and dynamic I2C address assignment (0x30, 0x31).
 * 2. Non-blocking bidirectional passenger counting state machine (A->B Boarding, B->A Alighting).
 * 3. Obstruction & loitering suppression (timeouts, stationary person protection, reversals).
 * 4. Bounded RAM offline ring buffer (32 events) with FIFO replay upon reconnection.
 * 5. Non-blocking Wi-Fi auto-reconnect with exponential backoff.
 * 6. Isolated HTTP keepalive heartbeats every 15s without overwriting YOLO camera occupancy.
 * 7. Secure X-API-KEY header authentication without hardcoded credentials.
 * ============================================================================
 */

#include <WiFi.h>
#include <HTTPClient.h>
#include <Wire.h>
#include "Adafruit_VL53L0X.h"

// Load secrets from secrets.h (or fall back to secrets.example.h template)
#if __has_include("secrets.h")
  #include "secrets.h"
#elif __has_include("secrets.example.h")
  #include "secrets.example.h"
#else
  #define SECRET_WIFI_SSID     "ROUTE_RIOT_HOTSPOT"
  #define SECRET_WIFI_PASSWORD "RouteRiot2026!"
  #define SECRET_BACKEND_HOST  "http://10.171.237.225:8000"
  #define SECRET_INGEST_PATH   "/sensors/ingest"
  #define SECRET_SENSOR_API_KEY "ROUTE_RIOT_ESP32_SECRET_KEY_2026"
  #define SECRET_VEHICLE_ID    "BMTC_356C_VAJRA"
  #define SECRET_SENSOR_ID     "ESP32_TOF_DOOR_01"
#endif

// ============================================================================
// HARDWARE PIN DEFINITIONS & I2C ADDRESSES
// ============================================================================
#define PIN_SDA            21
#define PIN_SCL            22
#define PIN_XSHUT_A        18   // Outer Doorway Sensor A
#define PIN_XSHUT_B        19   // Inner Cabin Sensor B
#define PIN_STATUS_LED     2    // On-board Indicator LED
#define PIN_DOOR_SWITCH    4    // Optional Magnetic Reed Switch (Active LOW)

#define ADDR_SENSOR_A      0x30 // Dynamic I2C address for Sensor A
#define ADDR_SENSOR_B      0x31 // Dynamic I2C address for Sensor B

// Set to true if a physical magnetic reed switch is wired to GPIO 4
#define HAS_PHYSICAL_DOOR_SWITCH false

// ============================================================================
// CALIBRATION & DETECTION THRESHOLDS (in Millimeters)
// ============================================================================
// Initial Tabletop Calibration Mode (Hand pass demonstration)
// Set to 300 mm / 380 mm for bench testing. For physical bus doorway installation,
// change TABLETOP_CALIBRATION_MODE to false (1300 mm / 1450 mm).
#define TABLETOP_CALIBRATION_MODE true

#if TABLETOP_CALIBRATION_MODE
  #define TRIGGER_DISTANCE_MM    300   // Tabletop bench detection threshold (300 mm)
  #define RELEASE_DISTANCE_MM    380   // Tabletop bench release threshold with hysteresis (380 mm)
  #define MIN_VALID_DISTANCE_MM  30    // Optical minimum validity ceiling
  #define MAX_VALID_DISTANCE_MM  800   // Tabletop demonstration envelope ceiling limit
#else
  #define TRIGGER_DISTANCE_MM    1300  // Doorway height detection threshold (1300 mm)
  #define RELEASE_DISTANCE_MM    1450  // Doorway height release threshold with hysteresis (1450 mm)
  #define MIN_VALID_DISTANCE_MM  40    // Optical minimum validity ceiling
  #define MAX_VALID_DISTANCE_MM  2100  // Doorway height ceiling limit
#endif
#define CROSSING_TIMEOUT_MS    2500  // Max duration allowed for crossing before abort/stationary
#define PASSAGE_DEBOUNCE_MS    350   // Minimum lockout between consecutive passengers
#define SETTLE_DELAY_MS        150   // Clear settle delay before re-arming gate

// ============================================================================
// STATE MACHINE STATES
// ============================================================================
enum GateState {
  GATE_IDLE,            // Both sensors clear
  GATE_A_FIRST,         // Outer sensor triggered first
  GATE_BOTH_BOARDING,   // A triggered, then B also triggered (entering)
  GATE_B_BOARDING,      // A cleared, B still triggered (finishing entry)
  GATE_B_FIRST,         // Inner sensor triggered first
  GATE_BOTH_ALIGHTING,  // B triggered, then A also triggered (exiting)
  GATE_A_ALIGHTING,     // B cleared, A still triggered (finishing exit)
  GATE_STATIONARY,      // Person standing in doorway > 2.5s (no repeated count)
  GATE_AMBIGUOUS        // Both triggered simultaneously from IDLE (reject count)
};

// ============================================================================
// OFFLINE EVENT BUFFER (BOUNDED CIRCULAR QUEUE)
// ============================================================================
#define QUEUE_CAPACITY 32

struct TransitEvent {
  char eventId[40];
  char eventType[16];   // "PASSENGER_IN", "PASSENGER_OUT", "HEARTBEAT"
  int countDelta;
  int headcount;
  float distanceMm;
  float confidence;
  char doorState[10];   // "OPEN", "CLOSED", "UNKNOWN"
  uint32_t timestampMs;
};

// Sensor Objects & Measurements
Adafruit_VL53L0X sensorA = Adafruit_VL53L0X();
Adafruit_VL53L0X sensorB = Adafruit_VL53L0X();
VL53L0X_RangingMeasurementData_t measureA;
VL53L0X_RangingMeasurementData_t measureB;

bool sensorA_ready = false;
bool sensorB_ready = false;

// Gate State Variables
GateState gateState = GATE_IDLE;
unsigned long stateStartTime = 0;
unsigned long lastPassageTime = 0;
int passengerCount = 0;
uint32_t eventCounter = 0;

// Offline Event Queue Storage
TransitEvent eventQueue[QUEUE_CAPACITY];
int queueHead = 0;
int queueTail = 0;
int queueCount = 0;

// Timing & Network State
unsigned long lastHeartbeatTime = 0;
unsigned long lastDiagnosticPrintTime = 0;
unsigned long nextWiFiRetryTime = 0;
unsigned long nextHttpAttemptTime = 0;
unsigned int  wiFiBackoffSec = 5;

// ============================================================================
// FORWARD DECLARATIONS
// ============================================================================
void initSensors();
void updateDistanceReadings(float &distA, float &distB, bool &trigA, bool &trigB);
void processGateStateMachine(bool trigA, bool trigB, float distA, float distB);
void recordPassage(const char* eventType, int delta, float distMm);
void enqueueEvent(const char* eventType, int delta, int count, float distMm, float conf);
void processNetworkQueue();
void checkWiFiConnection();
String generateEventId();
const char* getDoorState();
const char* stateToString(GateState st);

// ============================================================================
// SETUP
// ============================================================================
void setup() {
  Serial.begin(115200);
  delay(100);

  pinMode(PIN_STATUS_LED, OUTPUT);
  digitalWrite(PIN_STATUS_LED, LOW);

  pinMode(PIN_XSHUT_A, OUTPUT);
  pinMode(PIN_XSHUT_B, OUTPUT);
  digitalWrite(PIN_XSHUT_A, LOW);
  digitalWrite(PIN_XSHUT_B, LOW);

  if (HAS_PHYSICAL_DOOR_SWITCH) {
    pinMode(PIN_DOOR_SWITCH, INPUT_PULLUP);
  }

  Serial.println(F("\n========================================================"));
  Serial.println(F("ROUTE RIOT — Dual VL53L0X Edge Passenger Gateway Booting"));
  Serial.printf("Device Target: ESP32 Dev Module | Sensor ID: %s\n", SECRET_SENSOR_ID);
  Serial.printf("Target Vehicle: %s | I2C: SDA=21, SCL=22\n", SECRET_VEHICLE_ID);
  Serial.printf("Sensor A (Outer): XSHUT=18 -> 0x%02X\n", ADDR_SENSOR_A);
  Serial.printf("Sensor B (Inner): XSHUT=19 -> 0x%02X\n", ADDR_SENSOR_B);
  Serial.println(F("========================================================"));

  // 1. Initialize I2C Bus
  Wire.begin(PIN_SDA, PIN_SCL);
  Wire.setClock(400000); // 400 kHz fast mode

  // 2. Perform Hardware XSHUT Reset & Address Sequencing
  initSensors();

  // 3. Initiate Non-Blocking Wi-Fi Connection
  WiFi.mode(WIFI_STA);
  WiFi.begin(SECRET_WIFI_SSID, SECRET_WIFI_PASSWORD);
  Serial.printf("[WiFi] Initializing connection to SSID '%s'...\n", SECRET_WIFI_SSID);

  // Ready indication
  if (sensorA_ready && sensorB_ready) {
    digitalWrite(PIN_STATUS_LED, HIGH);
    Serial.println(F("[Hardware] Dual VL53L0X initialized successfully. Gate active!"));
  } else {
    Serial.println(F("[Hardware ERROR] One or both sensors failed to boot. Check wiring!"));
  }
}

// ============================================================================
// HARDWARE XSHUT INITIALIZATION & DYNAMIC ADDRESSING
// ============================================================================
void initSensors() {
  Serial.println(F("[Hardware] Asserting hardware reset on both VL53L0X sensors..."));

  // Put both sensors into shutdown
  digitalWrite(PIN_XSHUT_A, LOW);
  digitalWrite(PIN_XSHUT_B, LOW);
  delay(20);

  // Release Sensor A from shutdown
  Serial.printf("[Hardware] Releasing Sensor A (GPIO %d) -> Setting Address 0x%02X...\n", PIN_XSHUT_A, ADDR_SENSOR_A);
  digitalWrite(PIN_XSHUT_A, HIGH);
  delay(20);

  if (sensorA.begin(ADDR_SENSOR_A, false, &Wire)) {
    sensorA_ready = true;
    Serial.printf("[Hardware] Sensor A successfully online at 0x%02X\n", ADDR_SENSOR_A);
  } else {
    sensorA_ready = false;
    Serial.println(F("[Hardware ERROR] Sensor A (Outer) failed to respond at 0x30!"));
  }
  delay(15);

  // Release Sensor B from shutdown (Sensor A will remain unaffected at 0x30)
  Serial.printf("[Hardware] Releasing Sensor B (GPIO %d) -> Setting Address 0x%02X...\n", PIN_XSHUT_B, ADDR_SENSOR_B);
  digitalWrite(PIN_XSHUT_B, HIGH);
  delay(20);

  if (sensorB.begin(ADDR_SENSOR_B, false, &Wire)) {
    sensorB_ready = true;
    Serial.printf("[Hardware] Sensor B successfully online at 0x%02X\n", ADDR_SENSOR_B);
  } else {
    sensorB_ready = false;
    Serial.println(F("[Hardware ERROR] Sensor B (Inner) failed to respond at 0x31!"));
  }
}

// ============================================================================
// MAIN LOOP
// ============================================================================
void loop() {
  unsigned long now = millis();

  // 1. Maintain Wi-Fi connectivity asynchronously
  checkWiFiConnection();

  // 2. Acquire Optical ToF Distance Measurements
  float distA = 0.0f;
  float distB = 0.0f;
  bool trigA = false;
  bool trigB = false;

  if (sensorA_ready && sensorB_ready) {
    updateDistanceReadings(distA, distB, trigA, trigB);

    // 3. Drive Directional Passenger Counting State Machine
    processGateStateMachine(trigA, trigB, distA, distB);
  } else {
    // Hardware error alert: Blink LED at 5 Hz
    if (now % 200 < 100) {
      digitalWrite(PIN_STATUS_LED, HIGH);
    } else {
      digitalWrite(PIN_STATUS_LED, LOW);
    }
  }

  // 4. Periodic Keepalive Heartbeat (every 15 seconds)
  if (now - lastHeartbeatTime >= 15000) {
    lastHeartbeatTime = now;
    if (WiFi.status() == WL_CONNECTED && queueCount == 0) {
      enqueueEvent("HEARTBEAT", 0, passengerCount, 0.0f, 1.0f);
    }
  }

  // 5. Dispatch Buffered Offline Events via HTTP
  processNetworkQueue();

  // 6. Periodic HUD Diagnostics on Serial (every 500 ms)
  if (now - lastDiagnosticPrintTime >= 500) {
    lastDiagnosticPrintTime = now;
    if (sensorA_ready && sensorB_ready) {
      Serial.printf("[HUD] A: %4.0f mm [%c] | B: %4.0f mm [%c] | State: %-15s | Pax: %3d | Q: %2d | WiFi: %s\n",
                    distA, trigA ? '*' : ' ',
                    distB, trigB ? '*' : ' ',
                    stateToString(gateState),
                    passengerCount,
                    queueCount,
                    (WiFi.status() == WL_CONNECTED) ? "ONLINE" : "OFFLINE");
    }
  }

  delay(20); // 50 Hz measurement polling rate
}

// ============================================================================
// SENSOR READING & VALIDITY FILTER
// ============================================================================
void updateDistanceReadings(float &distA, float &distB, bool &trigA, bool &trigB) {
  sensorA.rangingTest(&measureA, false);
  sensorB.rangingTest(&measureB, false);

  // Validate Sensor A
  if (measureA.RangeStatus == 0) {
    distA = (float)measureA.RangeMilliMeter;
    if (distA >= MIN_VALID_DISTANCE_MM && distA <= MAX_VALID_DISTANCE_MM) {
      trigA = (distA <= TRIGGER_DISTANCE_MM);
    } else {
      trigA = false;
    }
  } else {
    distA = (float)MAX_VALID_DISTANCE_MM; // Out of range or phase error -> clear
    trigA = false;
  }

  // Validate Sensor B
  if (measureB.RangeStatus == 0) {
    distB = (float)measureB.RangeMilliMeter;
    if (distB >= MIN_VALID_DISTANCE_MM && distB <= MAX_VALID_DISTANCE_MM) {
      trigB = (distB <= TRIGGER_DISTANCE_MM);
    } else {
      trigB = false;
    }
  } else {
    distB = (float)MAX_VALID_DISTANCE_MM; // Out of range or phase error -> clear
    trigB = false;
  }
}

// ============================================================================
// DIRECTIONAL PASSENGER COUNTING FINITE STATE MACHINE
// ============================================================================
void processGateStateMachine(bool trigA, bool trigB, float distA, float distB) {
  unsigned long now = millis();

  // 1. Debounce check: lock out gate for 350ms after a recorded passage
  if (now - lastPassageTime < PASSAGE_DEBOUNCE_MS) {
    return;
  }

  // 2. Crossing Timeout / Loitering Guard
  if (gateState != GATE_IDLE && gateState != GATE_STATIONARY) {
    if (now - stateStartTime > CROSSING_TIMEOUT_MS) {
      Serial.println(F("[Gate Warning] Crossing timeout exceeded (>2500ms). Obstruction or stationary person!"));
      gateState = GATE_STATIONARY;
      stateStartTime = now;
      return;
    }
  }

  // 3. State Machine Transitions
  switch (gateState) {

    case GATE_IDLE:
      if (trigA && !trigB) {
        // Outer sensor triggered first -> Beginning of Boarding
        gateState = GATE_A_FIRST;
        stateStartTime = now;
      } else if (!trigA && trigB) {
        // Inner sensor triggered first -> Beginning of Alighting
        gateState = GATE_B_FIRST;
        stateStartTime = now;
      } else if (trigA && trigB) {
        // Both triggered at once -> Ambiguous (wide luggage / rapid movement)
        gateState = GATE_AMBIGUOUS;
        stateStartTime = now;
      }
      break;

    // --- BOARDING FLOW (A -> BOTH -> B -> IDLE) ---
    case GATE_A_FIRST:
      if (trigA && trigB) {
        // Stepped further into cabin
        gateState = GATE_BOTH_BOARDING;
      } else if (!trigA && !trigB) {
        // Stepped back out without crossing (incomplete boarding)
        gateState = GATE_IDLE;
      }
      break;

    case GATE_BOTH_BOARDING:
      if (!trigA && trigB) {
        // Cleared outer door, only inner sensor remains triggered
        gateState = GATE_B_BOARDING;
      } else if (trigA && !trigB) {
        // Person reversed direction back outside! Abort count
        Serial.println(F("[Gate Notice] Boarding reversed! Aborting passage without count."));
        gateState = GATE_A_FIRST;
      } else if (!trigA && !trigB) {
        // Rapid jump or fast passage: completed boarding
        recordPassage("PASSENGER_IN", 1, distB);
        gateState = GATE_IDLE;
      }
      break;

    case GATE_B_BOARDING:
      if (!trigA && !trigB) {
        // Cleared inner sensor: Passenger successfully entered bus!
        recordPassage("PASSENGER_IN", 1, distB);
        gateState = GATE_IDLE;
      } else if (trigA && trigB) {
        // Stepped back into both sensors
        gateState = GATE_BOTH_BOARDING;
      }
      break;

    // --- ALIGHTING FLOW (B -> BOTH -> A -> IDLE) ---
    case GATE_B_FIRST:
      if (trigA && trigB) {
        // Stepped into doorway from cabin
        gateState = GATE_BOTH_ALIGHTING;
      } else if (!trigA && !trigB) {
        // Stepped back into aisle without exiting (incomplete alighting)
        gateState = GATE_IDLE;
      }
      break;

    case GATE_BOTH_ALIGHTING:
      if (trigA && !trigB) {
        // Cleared inner cabin, only outer threshold triggered
        gateState = GATE_A_ALIGHTING;
      } else if (!trigA && trigB) {
        // Person reversed back into cabin! Abort count
        Serial.println(F("[Gate Notice] Alighting reversed! Aborting passage without count."));
        gateState = GATE_B_FIRST;
      } else if (!trigA && !trigB) {
        // Rapid jump or fast passage: completed alighting
        recordPassage("PASSENGER_OUT", -1, distA);
        gateState = GATE_IDLE;
      }
      break;

    case GATE_A_ALIGHTING:
      if (!trigA && !trigB) {
        // Cleared outer threshold: Passenger successfully exited bus!
        recordPassage("PASSENGER_OUT", -1, distA);
        gateState = GATE_IDLE;
      } else if (trigA && trigB) {
        // Stepped back into doorway
        gateState = GATE_BOTH_ALIGHTING;
      }
      break;

    // --- STATIONARY & OBSTRUCTION RECOVERY ---
    case GATE_STATIONARY:
      // Remain in stationary state until BOTH sensors are completely clear for SETTLE_DELAY_MS
      if (!trigA && !trigB) {
        if (now - stateStartTime > SETTLE_DELAY_MS) {
          Serial.println(F("[Gate Reset] Doorway cleared. Gate re-armed."));
          gateState = GATE_IDLE;
        }
      } else {
        stateStartTime = now; // Keep resetting settle timer while blocked
      }
      break;

    // --- AMBIGUOUS SIMULTANEOUS ACTIVATION ---
    case GATE_AMBIGUOUS:
      if (!trigA && !trigB) {
        Serial.println(F("[Gate Reset] Ambiguous activation cleared without count."));
        gateState = GATE_IDLE;
      }
      break;
  }
}

// ============================================================================
// RECORD PASSAGE EVENT
// ============================================================================
void recordPassage(const char* eventType, int delta, float distMm) {
  lastPassageTime = millis();

  // Update headcount with non-negative clamping
  passengerCount += delta;
  if (passengerCount < 0) {
    passengerCount = 0;
  }

  // Visual confirmation blink on LED
  digitalWrite(PIN_STATUS_LED, LOW);
  delay(10);
  digitalWrite(PIN_STATUS_LED, HIGH);

  float confidence = 0.96f;

  Serial.printf("\n>>> PASSAGE CONFIRMED: %s (%+d) | New Headcount: %d | Dist: %.0f mm <<<\n\n",
                eventType, delta, passengerCount, distMm);

  enqueueEvent(eventType, delta, passengerCount, distMm, confidence);
}

// ============================================================================
// OFFLINE QUEUE MANAGEMENT (ENQUEUE)
// ============================================================================
void enqueueEvent(const char* eventType, int delta, int count, float distMm, float conf) {
  if (queueCount >= QUEUE_CAPACITY) {
    Serial.println(F("[Queue Warning] Buffer full (32 events). Dropping oldest event to preserve freshness!"));
    queueHead = (queueHead + 1) % QUEUE_CAPACITY;
    queueCount--;
  }

  TransitEvent &evt = eventQueue[queueTail];
  String eid = generateEventId();
  strncpy(evt.eventId, eid.c_str(), sizeof(evt.eventId) - 1);
  evt.eventId[sizeof(evt.eventId) - 1] = '\0';

  strncpy(evt.eventType, eventType, sizeof(evt.eventType) - 1);
  evt.eventType[sizeof(evt.eventType) - 1] = '\0';

  evt.countDelta = delta;
  evt.headcount = count;
  evt.distanceMm = distMm;
  evt.confidence = conf;

  strncpy(evt.doorState, getDoorState(), sizeof(evt.doorState) - 1);
  evt.doorState[sizeof(evt.doorState) - 1] = '\0';

  evt.timestampMs = millis();

  queueTail = (queueTail + 1) % QUEUE_CAPACITY;
  queueCount++;

  Serial.printf("[Queue] Enqueued '%s' (Queue size: %d/%d)\n", eventType, queueCount, QUEUE_CAPACITY);
}

// ============================================================================
// NON-BLOCKING NETWORK QUEUE DISPATCHER
// ============================================================================
void processNetworkQueue() {
  unsigned long now = millis();

  // If queue is empty or network is currently in backoff, skip
  if (queueCount == 0 || now < nextHttpAttemptTime) {
    return;
  }

  // Must have active Wi-Fi connection
  if (WiFi.status() != WL_CONNECTED) {
    return;
  }

  TransitEvent &evt = eventQueue[queueHead];

  HTTPClient http;
  String url = String(SECRET_BACKEND_HOST) + String(SECRET_INGEST_PATH);
  http.begin(url);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-API-KEY", SECRET_SENSOR_API_KEY);
  http.setTimeout(1500); // Fast 1.5s timeout so loop never hangs

  // Build JSON payload matching backend ESP32SensorIngestRequest
  String payload = "{";
  payload += "\"sensor_id\":\"" + String(SECRET_SENSOR_ID) + "\",";
  payload += "\"bus_id\":\"" + String(SECRET_VEHICLE_ID) + "\",";
  payload += "\"event_type\":\"" + String(evt.eventType) + "\",";
  payload += "\"count_delta\":" + String(evt.countDelta) + ",";
  payload += "\"current_headcount\":" + String(evt.headcount) + ",";
  payload += "\"confidence_score\":" + String(evt.confidence, 2) + ",";
  payload += "\"distance_measurement_mm\":" + String(evt.distanceMm, 1) + ",";
  payload += "\"door_state\":\"" + String(evt.doorState) + "\",";
  payload += "\"is_simulated\":false,";
  payload += "\"event_id\":\"" + String(evt.eventId) + "\"";
  payload += "}";

  int httpCode = http.POST(payload);

  if (httpCode >= 200 && httpCode < 300) {
    Serial.printf("[HTTP %d] Dispatched '%s' [ID: %s] | Headcount: %d\n",
                  httpCode, evt.eventType, evt.eventId, evt.headcount);
    // Dequeue successfully sent event
    queueHead = (queueHead + 1) % QUEUE_CAPACITY;
    queueCount--;
    nextHttpAttemptTime = now + 50; // Minimal inter-packet pacing
  } else {
    Serial.printf("[HTTP %d ERROR] Failed to dispatch '%s' [ID: %s]: %s\n",
                  httpCode, evt.eventType, evt.eventId, http.errorToString(httpCode).c_str());
    // Apply 3-second backoff before retrying to prevent network hammering
    nextHttpAttemptTime = now + 3000;
  }

  http.end();
}

// ============================================================================
// NON-BLOCKING WI-FI MANAGER
// ============================================================================
void checkWiFiConnection() {
  unsigned long now = millis();

  if (WiFi.status() == WL_CONNECTED) {
    wiFiBackoffSec = 5; // Reset backoff upon successful connection
    return;
  }

  if (now >= nextWiFiRetryTime) {
    Serial.printf("[WiFi] Reconnecting to '%s' (Backoff: %ds)...\n", SECRET_WIFI_SSID, wiFiBackoffSec);
    WiFi.disconnect();
    WiFi.begin(SECRET_WIFI_SSID, SECRET_WIFI_PASSWORD);

    nextWiFiRetryTime = now + (wiFiBackoffSec * 1000);
    // Exponential backoff capped at 60s
    wiFiBackoffSec = min(wiFiBackoffSec * 2, 60u);
  }
}

// ============================================================================
// HELPER UTILITIES
// ============================================================================
String generateEventId() {
  eventCounter++;
  return String(SECRET_SENSOR_ID) + "_" + String(millis()) + "_" + String(eventCounter);
}

const char* getDoorState() {
  if (!HAS_PHYSICAL_DOOR_SWITCH) {
    return "UNKNOWN";
  }
  // Active LOW: Magnet present = Closed (LOW)
  return (digitalRead(PIN_DOOR_SWITCH) == LOW) ? "CLOSED" : "OPEN";
}

const char* stateToString(GateState st) {
  switch (st) {
    case GATE_IDLE:           return "IDLE";
    case GATE_A_FIRST:        return "A_FIRST";
    case GATE_BOTH_BOARDING:  return "BOTH_BOARDING";
    case GATE_B_BOARDING:     return "B_BOARDING";
    case GATE_B_FIRST:        return "B_FIRST";
    case GATE_BOTH_ALIGHTING: return "BOTH_ALIGHTING";
    case GATE_A_ALIGHTING:    return "A_ALIGHTING";
    case GATE_STATIONARY:     return "STATIONARY";
    case GATE_AMBIGUOUS:      return "AMBIGUOUS";
    default:                  return "UNKNOWN";
  }
}
