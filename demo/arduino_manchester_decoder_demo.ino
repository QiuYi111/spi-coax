/*
 * Manchester Decoder Demo for Arduino UNO - Arduino IDE Version
 *
 * DEPRECATED: 推荐使用PlatformIO版本以获得更好的开发体验
 * PlatformIO版本位于: platformio/arduino_manchester_decoder_demo/
 *
 * Receives Manchester encoded data from MAX10 and decodes it
 * Validates against expected test patterns and displays results
 *
 * Manchester encoding: bit=0 -> 0→1 transition, bit=1 -> 1→0 transition
 * Expected bit time: 4us (500kHz line rate, 250kbps data rate)
 *
 * Hardware connection:
 * - MAX10 manch_out → Arduino D2 (interrupt pin)
 * - MAX10 GND → Arduino GND
 * - MAX10 3.3V → Arduino 3.3V (optional for level matching)
 */

// ============================================================================
// Pin Definitions
// ============================================================================
const int MANCH_IN_PIN = 2;      // External interrupt 0
const int LED_TX_PIN = 13;       // Built-in LED for TX active indication
const int LED_ERROR_PIN = 12;    // Error LED
const int LED_SUCCESS_PIN = 11;  // Success LED

// ============================================================================
// Timing Constants (calibrated for 1.5MHz MAX10 clock - 12MHz/8)
// ============================================================================
const unsigned long BIT_TIME_US = 3;     // ~2.67us per bit (from 1.5MHz × 4 cycles)
const unsigned long HALF_BIT_TIME = 1;    // ~1.33us per half-bit (rounded to 1us)
const unsigned long TOLERANCE_US = 1;    // 1us tolerance for timing errors

// ============================================================================
// Test Pattern Definitions (must match MAX10 patterns exactly)
// ============================================================================
const uint8_t EXPECTED_PATTERNS[] = {
  0x55,  // 01010101 - Alternating pattern
  0xAA,  // 10101010 - Inverted alternating
  0xFF,  // 11111111 - All ones
  0x00,  // 00000000 - All zeros
  0x5A,  // 01011010 - Mixed pattern
  0xA5,  // 10100101 - Inverted mixed
  0x96,  // 10010110 - Complex pattern
  0x69   // 01101001 - Inverted complex
};
const int NUM_PATTERNS = sizeof(EXPECTED_PATTERNS);

// ============================================================================
// Decoder State Machine
// ============================================================================
enum DecoderState {
  WAITING_START,     // Waiting for transmission start
  WAITING_EDGE,      // Waiting for first edge of bit
  SAMPLING_HALF,     // In first half of bit
  SAMPLING_SECOND,   // In second half of bit
  BIT_COMPLETE       // Bit received, ready for next
};

// ============================================================================
// Global Variables
// ============================================================================
volatile DecoderState decoder_state = WAITING_START;
volatile unsigned long last_edge_time = 0;
volatile uint8_t current_byte = 0;
volatile int bit_position = 0;
volatile int pattern_index = 0;
volatile bool transmission_active = false;
volatile bool error_detected = false;

// Non-volatile variables for main loop
uint8_t received_patterns[NUM_PATTERNS];
int patterns_received = 0;
bool test_completed = false;

// ============================================================================
// Interrupt Service Routines
// ============================================================================

// Manchester edge detection interrupt
void manchester_isr() {
  unsigned long current_time = micros();
  bool current_level = digitalRead(MANCH_IN_PIN);
  static bool last_level = HIGH;

  // Detect transition
  if (current_level != last_level) {
    handle_manchester_edge(current_time, current_level);
    last_level = current_level;
  }
}

void handle_manchester_edge(unsigned long edge_time, bool level) {
  unsigned long time_since_last_edge = edge_time - last_edge_time;
  last_edge_time = edge_time;

  switch (decoder_state) {
    case WAITING_START:
      // First edge detected, start decoding
      decoder_state = WAITING_EDGE;
      transmission_active = true;
      current_byte = 0;
      bit_position = 0;
      pattern_index = 0;
      error_detected = false;
      break;

    case WAITING_EDGE:
      // Expecting edge at ~1.33us (half-bit time for 1.5MHz clock)
      // Allow tolerance of 1us, so valid range: 0.33us to 2.33us
      if (time_since_last_edge >= 1 && time_since_last_edge <= 2) {
        decoder_state = SAMPLING_HALF;
      } else {
        // Timing error - first edge should be at half-bit time
        error_detected = true;
        decoder_state = WAITING_START;
      }
      break;

    case SAMPLING_HALF:
      // Expecting edge at ~2.67us (full bit time)
      // Valid range: 1.67us to 3.67us
      if (time_since_last_edge >= 2 && time_since_last_edge <= 3) {
        decoder_state = BIT_COMPLETE;
      } else if (time_since_last_edge >= 1 && time_since_last_edge <= 2) {
        // Could be mid-bit transition (Manchester pattern 1→0 or 0→1)
        decoder_state = SAMPLING_SECOND;
      } else {
        // Timing error
        error_detected = true;
        decoder_state = WAITING_START;
      }
      break;

    case SAMPLING_SECOND:
      // This should be the edge to next bit (~1.33us)
      if (time_since_last_edge >= 1 && time_since_last_edge <= 2) {
        decoder_state = BIT_COMPLETE;
      } else {
        error_detected = true;
        decoder_state = WAITING_START;
      }
      break;

    case BIT_COMPLETE:
      // This starts a new bit
      decoder_state = WAITING_EDGE;
      break;
  }

  // Update LEDs
  digitalWrite(LED_TX_PIN, transmission_active);
  digitalWrite(LED_ERROR_PIN, error_detected);
}

// ============================================================================
// Manchester Decoding Logic
// ============================================================================

void process_bit() {
  if (decoder_state != BIT_COMPLETE) return;

  // Read current level to determine bit value
  bool current_level = digitalRead(MANCH_IN_PIN);

  // Manchester decoding:
  // If we're in second half and level equals first half, bit = 1
  // If level is different, bit = 0
  // Simplified: sample at middle of bit period
  bool bit_value;
  unsigned long time_since_edge = micros() - last_edge_time;

  if (time_since_edge > HALF_BIT_TIME) {
    // We're in second half of bit
    bit_value = current_level;  // bit = 1 if still high
  } else {
    // We're in first half of bit
    bit_value = !current_level;  // bit = 0 if currently high (means transition)
  }

  // Store bit in current byte (MSB first)
  if (bit_position < 8) {
    current_byte = (current_byte << 1) | bit_value;
    bit_position++;

    // Check if byte is complete
    if (bit_position == 8) {
      process_received_byte();
      current_byte = 0;
      bit_position = 0;
    }
  }

  decoder_state = WAITING_EDGE;
}

void process_received_byte() {
  if (pattern_index < NUM_PATTERNS) {
    received_patterns[pattern_index] = current_byte;
    patterns_received++;

    // Verify against expected pattern
    if (current_byte != EXPECTED_PATTERNS[pattern_index]) {
      error_detected = true;
      Serial.print("Pattern error at index ");
      Serial.print(pattern_index);
      Serial.print(": expected 0x");
      Serial.print(EXPECTED_PATTERNS[pattern_index], HEX);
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
    decoder_state = WAITING_START;
    digitalWrite(LED_TX_PIN, LOW);
  }
}

// ============================================================================
// Arduino Main Functions
// ============================================================================

void setup() {
  Serial.begin(115200);
  Serial.println("Manchester Decoder Demo - Starting up...");

  // Pin setup
  pinMode(MANCH_IN_PIN, INPUT_PULLUP);
  pinMode(LED_TX_PIN, OUTPUT);
  pinMode(LED_ERROR_PIN, OUTPUT);
  pinMode(LED_SUCCESS_PIN, OUTPUT);

  // Initialize LEDs
  digitalWrite(LED_TX_PIN, LOW);
  digitalWrite(LED_ERROR_PIN, LOW);
  digitalWrite(LED_SUCCESS_PIN, LOW);

  // Attach interrupt for Manchester input
  attachInterrupt(digitalPinToInterrupt(MANCH_IN_PIN), manchester_isr, CHANGE);

  // Initialize variables
  patterns_received = 0;
  test_completed = false;
  error_detected = false;

  Serial.println("Ready to receive Manchester data...");
  Serial.println("Press the start button on MAX10 to begin transmission");
  Serial.println();
}

void loop() {
  // Process any pending bits
  process_bit();

  // Check for transmission timeout
  static unsigned long last_activity = 0;
  if (transmission_active && (micros() - last_activity > 1000000)) { // 1 second timeout
    Serial.println("Transmission timeout - reset decoder");
    transmission_active = false;
    decoder_state = WAITING_START;
    digitalWrite(LED_TX_PIN, LOW);
  }

  // Update last activity time if transmission is active
  if (transmission_active) {
    last_activity = micros();
  }

  // Display test results when completed
  if (test_completed) {
    display_test_results();
    test_completed = false;  // Reset for next test
  }

  // Small delay to prevent overwhelming the serial output
  delay(10);
}

void display_test_results() {
  Serial.println("\n=== Manchester Decoder Test Results ===");
  Serial.print("Patterns received: ");
  Serial.print(patterns_received);
  Serial.print("/");
  Serial.println(NUM_PATTERNS);

  int correct_patterns = 0;
  for (int i = 0; i < patterns_received; i++) {
    Serial.print("Pattern ");
    Serial.print(i);
    Serial.print(": Expected 0x");
    Serial.print(EXPECTED_PATTERNS[i], HEX);
    Serial.print(", Received 0x");
    Serial.print(received_patterns[i], HEX);

    if (received_patterns[i] == EXPECTED_PATTERNS[i]) {
      Serial.println(" ✓");
      correct_patterns++;
    } else {
      Serial.println(" ✗");
    }
  }

  Serial.print("\nSuccess rate: ");
  Serial.print(correct_patterns * 100 / patterns_received);
  Serial.println("%");

  if (correct_patterns == patterns_received && patterns_received == NUM_PATTERNS) {
    Serial.println("🎉 All patterns decoded successfully!");
    digitalWrite(LED_SUCCESS_PIN, HIGH);
  } else {
    Serial.println("❌ Some patterns failed to decode");
    digitalWrite(LED_ERROR_PIN, HIGH);
  }

  Serial.println("\nReady for next test...");
  Serial.println("Press the start button on MAX10 to begin transmission");

  // Reset for next test
  patterns_received = 0;
  error_detected = false;
  digitalWrite(LED_SUCCESS_PIN, LOW);
  digitalWrite(LED_ERROR_PIN, LOW);

  // Clear decoder state
  decoder_state = WAITING_START;
  transmission_active = false;
}