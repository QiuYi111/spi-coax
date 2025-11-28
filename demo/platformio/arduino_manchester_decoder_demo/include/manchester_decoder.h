/*
 * Manchester Decoder Class Header
 *
 * PlatformIO-compatible Manchester decoder with advanced features:
 * - Edge detection and timing analysis
 * - Pattern validation and error reporting
 * - LED status indicators
 * - Configurable timing parameters
 */

#ifndef MANCHESTER_DECODER_H
#define MANCHESTER_DECODER_H

#include <Arduino.h>

// ============================================================================
// Configuration Constants
// ============================================================================
const unsigned long DEFAULT_BIT_TIME_US = 4;     // 4us per bit (from 1MHz/4 cycles)
const unsigned long DEFAULT_HALF_BIT_TIME = DEFAULT_BIT_TIME_US / 2;
const unsigned long DEFAULT_TOLERANCE_US = 1;    // 1us tolerance for timing errors
const unsigned long DEFAULT_TIMEOUT_MS = 1000;   // Transmission timeout

// Default test patterns (can be overridden)
const uint8_t DEFAULT_PATTERNS[] = {
  0x55, 0xAA, 0xFF, 0x00, 0x5A, 0xA5, 0x96, 0x69
};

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
// Manchester Decoder Class
// ============================================================================
class ManchesterDecoder {
private:
  // Pin configuration
  int input_pin;
  int led_tx_pin;
  int led_error_pin;
  int led_success_pin;

  // Timing parameters
  unsigned long bit_time_us;
  unsigned long half_bit_time;
  unsigned long tolerance_us;
  unsigned long timeout_ms;

  // State variables
  volatile DecoderState state;
  volatile unsigned long last_edge_time;
  volatile uint8_t current_byte;
  volatile int bit_position;
  volatile int pattern_index;
  volatile bool transmission_active;
  volatile bool error_detected;
  volatile bool last_level;

  // Test data
  const uint8_t* expected_patterns;
  int num_patterns;
  uint8_t* received_patterns;
  int patterns_received;
  bool test_completed;

  // Activity tracking
  volatile unsigned long last_activity_time;

public:
  // Constructor
  ManchesterDecoder(int input_pin = 2,
                   int led_tx = 13,
                   int led_error = 12,
                   int led_success = 11);

  // Destructor
  ~ManchesterDecoder();

  // Initialization
  void init();
  void reset();

  // Configuration
  void setTiming(unsigned long bit_time_us = DEFAULT_BIT_TIME_US,
                unsigned long tolerance_us = DEFAULT_TOLERANCE_US,
                unsigned long timeout_ms = DEFAULT_TIMEOUT_MS);

  void setExpectedPatterns(const uint8_t* patterns, int count);

  // Main processing
  void update();
  void resetForNextTest();

  // Status queries
  bool isTransmissionActive() const { return transmission_active; }
  bool isTestCompleted() const { return test_completed; }
  bool isErrorDetected() const { return error_detected; }
  int getPatternsReceived() const { return patterns_received; }
  int getSuccessRate() const;

  // Results and reporting
  void displayTestResults();
  void printDebugInfo() const;
  void printTimingStats() const;

  // Interrupt service routine (static)
  static void isr_wrapper();

private:
  // Internal methods
  void handleEdge(unsigned long edge_time, bool level);
  void processBit();
  void processReceivedByte();
  void updateLEDs();
  void checkTimeout();

  // Validation
  bool validateTiming(unsigned long time_diff) const;
  bool validateByte(uint8_t received, uint8_t expected) const;

  // Static instance for ISR
  static ManchesterDecoder* instance;
};

// ============================================================================
// Inline Methods
// ============================================================================
inline int ManchesterDecoder::getSuccessRate() const {
  if (num_patterns == 0) return 0;
  int correct = 0;
  for (int i = 0; i < patterns_received && i < num_patterns; i++) {
    if (received_patterns[i] == expected_patterns[i]) {
      correct++;
    }
  }
  return (correct * 100) / patterns_received;
}

inline bool ManchesterDecoder::validateTiming(unsigned long time_diff) const {
  return abs(time_diff - half_bit_time) <= tolerance_us ||
         abs(time_diff - bit_time_us) <= tolerance_us;
}

inline bool ManchesterDecoder::validateByte(uint8_t received, uint8_t expected) const {
  return received == expected;
}

#endif // MANCHESTER_DECODER_H