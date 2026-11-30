/**
 * ============================================================================
 * ROUTE RIOT — Dual VL53L0X Standalone Hardware Diagnostic & Bench Testing Tool
 * ============================================================================
 * Target Board: ESP32 Dev Module (ESP32-WROOM-32)
 * Sensors: Two STMicroelectronics VL53L0X Time-of-Flight Sensors
 *
 * Pinout:
 * - GPIO 21 -> SDA (Shared)
 * - GPIO 22 -> SCL (Shared)
 * - GPIO 18 -> Sensor A XSHUT (Outer Doorway Threshold)
 * - GPIO 19 -> Sensor B XSHUT (Inner Cabin Threshold)
 * - GPIO 2  -> Status LED
 *
 * Diagnostic Features:
 * 1. Pre-boot I2C bus scan (verifies no address collision).
 * 2. Step-by-step XSHUT pin toggling and dynamic address assignment (0x30, 0x31).
 * 3. Post-boot I2C bus verification scan.
 * 4. Real-time 10 Hz live distance reporting with threshold visualizers.
 * 5. Hand-waving crossing test (detects A->B entry and B->A exit).
 * ============================================================================
 */

#include <Wire.h>
#include "Adafruit_VL53L0X.h"

#define PIN_SDA            21
#define PIN_SCL            22
#define PIN_XSHUT_A        18
#define PIN_XSHUT_B        19
#define PIN_STATUS_LED     2

#define ADDR_SENSOR_A      0x30
#define ADDR_SENSOR_B      0x31

#define TABLETOP_CALIBRATION_MODE true

#if TABLETOP_CALIBRATION_MODE
  #define TRIGGER_DIST_MM    300   // Tabletop bench threshold (300 mm)
  #define RELEASE_DIST_MM    380   // Tabletop bench release (380 mm)
#else
  #define TRIGGER_DIST_MM    1300  // Doorway threshold (1300 mm)
  #define RELEASE_DIST_MM    1450  // Doorway release (1450 mm)
#endif

Adafruit_VL53L0X sensorA = Adafruit_VL53L0X();
Adafruit_VL53L0X sensorB = Adafruit_VL53L0X();

VL53L0X_RangingMeasurementData_t measureA;
VL53L0X_RangingMeasurementData_t measureB;

bool sensorA_ok = false;
bool sensorB_ok = false;

// Simple passage test state
int testBoardings = 0;
int testAlightings = 0;
enum TestState { TEST_IDLE, TEST_A_FIRST, TEST_B_FIRST };
TestState testState = TEST_IDLE;
unsigned long testStateTime = 0;

void scanI2CBus(const char* label) {
  Serial.printf("\n--- I2C Bus Scan: %s ---\n", label);
  byte count = 0;
  for (byte i = 1; i < 127; i++) {
    Wire.beginTransmission(i);
    byte error = Wire.endTransmission();
    if (error == 0) {
      Serial.printf("  [I2C FOUND] Device responding at address 0x%02X", i);
      if (i == 0x29) Serial.print(" (Default VL53L0X Boot Address)");
      if (i == ADDR_SENSOR_A) Serial.print(" (Sensor A - Outer)");
      if (i == ADDR_SENSOR_B) Serial.print(" (Sensor B - Inner)");
      Serial.println();
      count++;
    }
  }
  if (count == 0) {
    Serial.println("  [I2C WARNING] No I2C devices found on bus!");
  } else {
    Serial.printf("  Total devices discovered: %d\n", count);
  }
  Serial.println("----------------------------------------------\n");
}

void setup() {
  Serial.begin(115200);
  delay(200);

  pinMode(PIN_STATUS_LED, OUTPUT);
  digitalWrite(PIN_STATUS_LED, LOW);

  pinMode(PIN_XSHUT_A, OUTPUT);
  pinMode(PIN_XSHUT_B, OUTPUT);
  digitalWrite(PIN_XSHUT_A, LOW);
  digitalWrite(PIN_XSHUT_B, LOW);

  Serial.println(F("\n========================================================"));
  Serial.println(F("ROUTE RIOT — Dual VL53L0X Standalone Hardware Diagnostic"));
  Serial.println(F("Firmware Target: ESP32 Dev Module (I2C: SDA=21, SCL=22)"));
  Serial.println(F("Sensor A (Outer): XSHUT=GPIO 18 -> Target 0x30"));
  Serial.println(F("Sensor B (Inner): XSHUT=GPIO 19 -> Target 0x31"));
  Serial.println(F("========================================================"));

  Wire.begin(PIN_SDA, PIN_SCL);
  Wire.setClock(400000);

  // Scan before bringing sensors out of reset
  scanI2CBus("Pre-Reset Baseline (Both XSHUT pins LOW)");

  // 1. Release Sensor A
  Serial.println(F("[Step 1] Bringing Sensor A (GPIO 18) out of reset..."));
  digitalWrite(PIN_XSHUT_A, HIGH);
  delay(25);

  if (sensorA.begin(ADDR_SENSOR_A, false, &Wire)) {
    sensorA_ok = true;
    Serial.printf("  -> [PASS] Sensor A successfully configured at 0x%02X\n", ADDR_SENSOR_A);
  } else {
    sensorA_ok = false;
    Serial.println(F("  -> [FAIL] Sensor A failed to initialize at 0x30!"));
  }

  // 2. Release Sensor B
  Serial.println(F("[Step 2] Bringing Sensor B (GPIO 19) out of reset..."));
  digitalWrite(PIN_XSHUT_B, HIGH);
  delay(25);

  if (sensorB.begin(ADDR_SENSOR_B, false, &Wire)) {
    sensorB_ok = true;
    Serial.printf("  -> [PASS] Sensor B successfully configured at 0x%02X\n", ADDR_SENSOR_B);
  } else {
    sensorB_ok = false;
    Serial.println(F("  -> [FAIL] Sensor B failed to initialize at 0x31!"));
  }

  // Final Bus Scan
  scanI2CBus("Post-Initialization (Target: 0x30 and 0x31 should be present)");

  if (sensorA_ok && sensorB_ok) {
    digitalWrite(PIN_STATUS_LED, HIGH);
    Serial.println(F(">>> HARDWARE STATUS: ALL SENSORS READY. STARTING LIVE STREAM <<<\n"));
    Serial.println(F("Wave hand from A to B to simulate BOARDING (+1)."));
    Serial.println(F("Wave hand from B to A to simulate ALIGHTING (-1).\n"));
  } else {
    Serial.println(F(">>> HARDWARE ERROR: CHECK WIRING AND PULL-UP RESISTORS <<<\n"));
  }
}

void loop() {
  if (!sensorA_ok || !sensorB_ok) {
    // Error indicator: Fast blink LED
    digitalWrite(PIN_STATUS_LED, !digitalRead(PIN_STATUS_LED));
    delay(200);
    return;
  }

  // Read Sensor A
  sensorA.rangingTest(&measureA, false);
  float distA = (measureA.RangeStatus == 0) ? (float)measureA.RangeMilliMeter : 9999.0f;
  bool trigA = (distA <= TRIGGER_DIST_MM);

  // Read Sensor B
  sensorB.rangingTest(&measureB, false);
  float distB = (measureB.RangeStatus == 0) ? (float)measureB.RangeMilliMeter : 9999.0f;
  bool trigB = (distB <= TRIGGER_DIST_MM);

  // Simple hand-waving crossing test
  unsigned long now = millis();
  if (testState == TEST_IDLE) {
    if (trigA && !trigB) {
      testState = TEST_A_FIRST;
      testStateTime = now;
    } else if (!trigA && trigB) {
      testState = TEST_B_FIRST;
      testStateTime = now;
    }
  } else if (testState == TEST_A_FIRST) {
    if (!trigA && trigB) {
      // Completed A -> B crossing!
      testBoardings++;
      Serial.printf("\n*** [TEST DETECTED] Boarding Passage (Outer A -> Inner B)! Total In: %d ***\n\n", testBoardings);
      digitalWrite(PIN_STATUS_LED, LOW);
      delay(50);
      digitalWrite(PIN_STATUS_LED, HIGH);
      testState = TEST_IDLE;
    } else if (!trigA && !trigB && (now - testStateTime > 1500)) {
      testState = TEST_IDLE; // Timeout reset
    }
  } else if (testState == TEST_B_FIRST) {
    if (trigA && !trigB) {
      // Completed B -> A crossing!
      testAlightings++;
      Serial.printf("\n*** [TEST DETECTED] Alighting Passage (Inner B -> Outer A)! Total Out: %d ***\n\n", testAlightings);
      digitalWrite(PIN_STATUS_LED, LOW);
      delay(50);
      digitalWrite(PIN_STATUS_LED, HIGH);
      testState = TEST_IDLE;
    } else if (!trigA && !trigB && (now - testStateTime > 1500)) {
      testState = TEST_IDLE; // Timeout reset
    }
  }

  // Live Terminal Stream
  Serial.printf("[DIAG] Sensor A (0x30): %4.0f mm [%c]  |  Sensor B (0x31): %4.0f mm [%c]  |  In: %2d  Out: %2d\n",
                distA, trigA ? '*' : ' ',
                distB, trigB ? '*' : ' ',
                testBoardings, testAlightings);

  delay(100); // 10 Hz update rate
}
