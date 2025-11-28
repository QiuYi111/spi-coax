/*
 * Manchester Decoder Demo - PlatformIO Version
 *
 * Receives Manchester encoded data from MAX10 and decodes it
 * Validates against expected test patterns and displays results
 *
 * Hardware connection:
 * - MAX10 manch_out → Arduino D2 (interrupt pin)
 * - MAX10 GND → Arduino GND
 * - MAX10 3.3V → Arduino 3.3V
 */

#include <Arduino.h>
#include "manchester_decoder.h"

// ============================================================================
// Pin Definitions
// ============================================================================
const int MANCH_IN_PIN = 2;      // External interrupt 0
const int LED_TX_PIN = 13;       // Built-in LED for TX active indication
const int LED_ERROR_PIN = 12;    // Error LED
const int LED_SUCCESS_PIN = 11;  // Success LED

// ============================================================================
// Global Objects
// ============================================================================
ManchesterDecoder decoder(MANCH_IN_PIN, LED_TX_PIN, LED_ERROR_PIN, LED_SUCCESS_PIN);

// Test data (must match MAX10 patterns exactly)
const uint8_t EXPECTED_PATTERNS[] = {
  0x55, 0xAA, 0xFF, 0x00, 0x5A, 0xA5, 0x96, 0x69
};

// ============================================================================
// Arduino Functions
// ============================================================================

void setup() {
  // Initialize serial communication
  Serial.begin(115200);
  while (!Serial && millis() < 3000) {} // Wait for serial connection

  Serial.println("Manchester Decoder Demo - Starting up...");
  Serial.println("PlatformIO Version - Arduino UNO");
  Serial.println();

  // Initialize decoder
  decoder.init();

  // Set expected patterns
  decoder.setExpectedPatterns(EXPECTED_PATTERNS, sizeof(EXPECTED_PATTERNS));

  Serial.println("Ready to receive Manchester data...");
  Serial.println("Press the start button on MAX10 to begin transmission");
  Serial.println();

  // Debug information
  #ifdef DEBUG_MANCHESTER
  Serial.println("Debug mode enabled");
  Serial.print("Input pin: "); Serial.println(MANCH_IN_PIN);
  Serial.print("Expected patterns: "); Serial.println(sizeof(EXPECTED_PATTERNS));
  Serial.println();
  #endif
}

void loop() {
  // Update decoder state machine
  decoder.update();

  // Check if test is completed
  if (decoder.isTestCompleted()) {
    decoder.displayTestResults();
    decoder.resetForNextTest();

    Serial.println("\nReady for next test...");
    Serial.println("Press the start button on MAX10 to begin transmission");
  }

  // Small delay to prevent overwhelming the serial output
  delay(1);
}