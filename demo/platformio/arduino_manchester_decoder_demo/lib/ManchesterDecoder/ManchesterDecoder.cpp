/*
 * Manchester Decoder Class Implementation
 *
 * Advanced Manchester decoder with timing analysis, error detection,
 * and comprehensive reporting capabilities.
 */

#include "ManchesterDecoder.h"

// Static instance for ISR
ManchesterDecoder* ManchesterDecoder::instance = nullptr;

// ============================================================================
// Constructor and Destructor
// ============================================================================

ManchesterDecoder::ManchesterDecoder(int input_pin,
                                   int led_tx,
                                   int led_error,
                                   int led_success)
  : input_pin(input_pin),
    led_tx_pin(led_tx),
    led_error_pin(led_error),
    led_success_pin(led_success),
    bit_time_us(DEFAULT_BIT_TIME_US),
    half_bit_time(DEFAULT_HALF_BIT_TIME),
    tolerance_us(DEFAULT_TOLERANCE_US),
    timeout_ms(DEFAULT_TIMEOUT_MS),
    expected_patterns(DEFAULT_PATTERNS),
    num_patterns(sizeof(DEFAULT_PATTERNS)),
    received_patterns(nullptr),
    patterns_received(0),
    test_completed(false)
{
  // Allocate memory for received patterns
  received_patterns = new uint8_t[num_patterns];

  // Set static instance for ISR
  instance = this;
}

ManchesterDecoder::~ManchesterDecoder() {
  if (received_patterns) {
    delete[] received_patterns;
  }
  instance = nullptr;
}

// ============================================================================
// Initialization and Configuration
// ============================================================================

void ManchesterDecoder::init() {
  // Initialize pins
  pinMode(input_pin, INPUT_PULLUP);
  pinMode(led_tx_pin, OUTPUT);
  pinMode(led_error_pin, OUTPUT);
  pinMode(led_success_pin, OUTPUT);

  // Initialize LEDs
  digitalWrite(led_tx_pin, LOW);
  digitalWrite(led_error_pin, LOW);
  digitalWrite(led_success_pin, LOW);

  // Reset state
  reset();

  // Attach interrupt
  attachInterrupt(digitalPinToInterrupt(input_pin), isr_wrapper, CHANGE);

  #ifdef DEBUG_MANCHESTER
  Serial.println("ManchesterDecoder initialized");
  Serial.print("Input pin: "); Serial.println(input_pin);
  Serial.print("Bit time: "); Serial.print(bit_time_us); Serial.println("us");
  #endif
}

void ManchesterDecoder::reset() {
  // Reset state variables
  state = WAITING_START;
  last_edge_time = 0;
  current_byte = 0;
  bit_position = 0;
  pattern_index = 0;
  transmission_active = false;
  error_detected = false;
  last_level = HIGH;
  last_activity_time = millis();

  // Reset test data
  patterns_received = 0;
  test_completed = false;

  // Clear received patterns
  if (received_patterns) {
    memset(received_patterns, 0, num_patterns);
  }

  // Update LEDs
  updateLEDs();
}

void ManchesterDecoder::setTiming(unsigned long bit_time, unsigned long tolerance, unsigned long timeout) {
  bit_time_us = bit_time;
  half_bit_time = bit_time / 2;
  tolerance_us = tolerance;
  timeout_ms = timeout;

  #ifdef DEBUG_MANCHESTER
  Serial.println("Timing updated:");
  Serial.print("  Bit time: "); Serial.print(bit_time_us); Serial.println("us");
  Serial.print("  Half bit: "); Serial.print(half_bit_time); Serial.println("us");
  Serial.print("  Tolerance: "); Serial.print(tolerance_us); Serial.println("us");
  #endif
}

void ManchesterDecoder::setExpectedPatterns(const uint8_t* patterns, int count) {
  expected_patterns = patterns;
  num_patterns = count;

  // Reallocate memory if needed
  if (received_patterns) {
    delete[] received_patterns;
  }
  received_patterns = new uint8_t[num_patterns];

  #ifdef DEBUG_MANCHESTER
  Serial.print("Expected patterns set: ");
  Serial.println(num_patterns);
  #endif
}

// ============================================================================
// Main Processing
// ============================================================================

void ManchesterDecoder::update() {
  // Process any pending bits
  processBit();

  // Check for timeout
  checkTimeout();

  // Update LED status
  updateLEDs();
}

void ManchesterDecoder::resetForNextTest() {
  patterns_received = 0;
  test_completed = false;
  error_detected = false;
  transmission_active = false;
  state = WAITING_START;

  // Clear received patterns
  if (received_patterns) {
    memset(received_patterns, 0, num_patterns);
  }

  digitalWrite(led_success_pin, LOW);
  digitalWrite(led_error_pin, LOW);
}

// ============================================================================
// Interrupt Service Routines
// ============================================================================

void ManchesterDecoder::isr_wrapper() {
  if (instance) {
    unsigned long current_time = micros();
    bool current_level = digitalRead(instance->input_pin);

    // Detect transition
    if (current_level != instance->last_level) {
      instance->handleEdge(current_time, current_level);
      instance->last_level = current_level;
    }
  }
}

void ManchesterDecoder::handleEdge(unsigned long edge_time, bool level) {
  unsigned long time_since_last_edge = edge_time - last_edge_time;
  last_edge_time = edge_time;
  last_activity_time = millis();

  #ifdef VERBOSE_LOGGING
  Serial.print("Edge: ");
  Serial.print(level ? "HIGH" : "LOW");
  Serial.print(" @ ");
  Serial.print(time_since_last_edge);
  Serial.println("us");
  #endif

  switch (state) {
    case WAITING_START:
      // First edge detected, start decoding
      state = WAITING_EDGE;
      transmission_active = true;
      current_byte = 0;
      bit_position = 0;
      pattern_index = 0;
      error_detected = false;

      #ifdef DEBUG_MANCHESTER
      Serial.println("Transmission started");
      #endif
      break;

    case WAITING_EDGE:
      // Expecting edge at half-bit time
      if (validateTiming(time_since_last_edge)) {
        state = SAMPLING_HALF;
      } else {
        // Timing error
        error_detected = true;
        state = WAITING_START;
        transmission_active = false;

        #ifdef DEBUG_MANCHESTER
        Serial.print("Timing error in WAITING_EDGE: ");
        Serial.print(time_since_last_edge);
        Serial.println("us");
        #endif
      }
      break;

    case SAMPLING_HALF:
      // Expecting edge at full bit time
      if (abs(time_since_last_edge - bit_time_us) <= tolerance_us) {
        state = BIT_COMPLETE;
      } else {
        // Could be mid-bit transition (Manchester pattern)
        state = SAMPLING_SECOND;
      }
      break;

    case SAMPLING_SECOND:
      // This should be the edge to next bit
      if (validateTiming(time_since_last_edge)) {
        state = BIT_COMPLETE;
      } else {
        error_detected = true;
        state = WAITING_START;
        transmission_active = false;

        #ifdef DEBUG_MANCHESTER
        Serial.print("Timing error in SAMPLING_SECOND: ");
        Serial.print(time_since_last_edge);
        Serial.println("us");
        #endif
      }
      break;

    case BIT_COMPLETE:
      // This starts a new bit
      state = WAITING_EDGE;
      break;
  }
}

// ============================================================================
// Manchester Decoding Logic
// ============================================================================

void ManchesterDecoder::processBit() {
  if (state != BIT_COMPLETE) return;

  // Read current level to determine bit value
  bool current_level = digitalRead(input_pin);

  // Manchester decoding logic
  bool bit_value;
  unsigned long time_since_edge = micros() - last_edge_time;

  if (time_since_edge > half_bit_time) {
    // We're in second half of bit
    bit_value = current_level;  // bit = 1 if still high
  } else {
    // We're in first half of bit
    bit_value = !current_level;  // bit = 0 if currently high
  }

  #ifdef VERBOSE_LOGGING
  Serial.print("Bit decoded: ");
  Serial.print(bit_value);
  Serial.print(" (pos: ");
  Serial.print(bit_position);
  Serial.println(")");
  #endif

  // Store bit in current byte (MSB first)
  if (bit_position < 8) {
    current_byte = (current_byte << 1) | bit_value;
    bit_position++;

    // Check if byte is complete
    if (bit_position == 8) {
      processReceivedByte();
      current_byte = 0;
      bit_position = 0;
    }
  }

  state = WAITING_EDGE;
}

void ManchesterDecoder::processReceivedByte() {
  if (pattern_index < num_patterns) {
    received_patterns[pattern_index] = current_byte;
    patterns_received++;

    // Verify against expected pattern
    bool is_correct = validateByte(current_byte, expected_patterns[pattern_index]);

    if (!is_correct) {
      error_detected = true;
      Serial.print("Pattern error at index ");
      Serial.print(pattern_index);
      Serial.print(": expected 0x");
      Serial.print(expected_patterns[pattern_index], HEX);
      Serial.print(", got 0x");
      Serial.println(current_byte, HEX);
    } else {
      Serial.print("Pattern ");
      Serial.print(pattern_index);
      Serial.print(" OK: 0x");
      Serial.println(current_byte, HEX);
    }

    pattern_index++;
  } else {
    // All patterns received
    test_completed = true;
    transmission_active = false;
    state = WAITING_START;

    #ifdef DEBUG_MANCHESTER
    Serial.println("All patterns received - test completed");
    #endif
  }
}

// ============================================================================
// Utility Methods
// ============================================================================

void ManchesterDecoder::checkTimeout() {
  if (transmission_active && (millis() - last_activity_time > timeout_ms)) {
    Serial.println("Transmission timeout - reset decoder");
    transmission_active = false;
    state = WAITING_START;
    error_detected = true;
  }
}

void ManchesterDecoder::updateLEDs() {
  digitalWrite(led_tx_pin, transmission_active);
  digitalWrite(led_error_pin, error_detected);
}

// ============================================================================
// Results and Reporting
// ============================================================================

void ManchesterDecoder::displayTestResults() {
  Serial.println("\n=== Manchester Decoder Test Results ===");
  Serial.print("Patterns received: ");
  Serial.print(patterns_received);
  Serial.print("/");
  Serial.println(num_patterns);

  int correct_patterns = 0;
  for (int i = 0; i < patterns_received && i < num_patterns; i++) {
    Serial.print("Pattern ");
    Serial.print(i);
    Serial.print(": Expected 0x");
    Serial.print(expected_patterns[i], HEX);
    Serial.print(", Received 0x");
    Serial.print(received_patterns[i], HEX);

    if (validateByte(received_patterns[i], expected_patterns[i])) {
      Serial.println(" ✓");
      correct_patterns++;
    } else {
      Serial.println(" ✗");
    }
  }

  Serial.print("\nSuccess rate: ");
  Serial.print(getSuccessRate());
  Serial.println("%");

  if (getSuccessRate() == 100 && patterns_received == num_patterns) {
    Serial.println("🎉 All patterns decoded successfully!");
    digitalWrite(led_success_pin, HIGH);
  } else {
    Serial.println("❌ Some patterns failed to decode");
  }
}

void ManchesterDecoder::printDebugInfo() const {
  Serial.println("\n=== Manchester Decoder Debug Info ===");
  Serial.print("State: ");
  switch (state) {
    case WAITING_START: Serial.println("WAITING_START"); break;
    case WAITING_EDGE: Serial.println("WAITING_EDGE"); break;
    case SAMPLING_HALF: Serial.println("SAMPLING_HALF"); break;
    case SAMPLING_SECOND: Serial.println("SAMPLING_SECOND"); break;
    case BIT_COMPLETE: Serial.println("BIT_COMPLETE"); break;
    default: Serial.println("UNKNOWN"); break;
  }

  Serial.print("Transmission active: "); Serial.println(transmission_active);
  Serial.print("Error detected: "); Serial.println(error_detected);
  Serial.print("Current byte: 0x"); Serial.println(current_byte, HEX);
  Serial.print("Bit position: "); Serial.println(bit_position);
  Serial.print("Pattern index: "); Serial.println(pattern_index);
}

void ManchesterDecoder::printTimingStats() const {
  Serial.println("\n=== Timing Configuration ===");
  Serial.print("Bit time: "); Serial.print(bit_time_us); Serial.println("us");
  Serial.print("Half bit time: "); Serial.print(half_bit_time); Serial.println("us");
  Serial.print("Tolerance: "); Serial.print(tolerance_us); Serial.println("us");
  Serial.print("Timeout: "); Serial.print(timeout_ms); Serial.println("ms");
}