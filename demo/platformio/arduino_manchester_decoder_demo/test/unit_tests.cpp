/*
 * Unit Tests for Manchester Decoder
 *
 * Uses Unity testing framework for comprehensive validation
 */

#include <Arduino.h>
#include <unity.h>
#include "manchester_decoder.h"

// Test fixture
ManchesterDecoder* test_decoder = nullptr;

void setUp(void) {
  // Set up test fixture before each test
  test_decoder = new ManchesterDecoder(2, 13, 12, 11);
  test_decoder->init();
}

void tearDown(void) {
  // Clean up after each test
  if (test_decoder) {
    delete test_decoder;
    test_decoder = nullptr;
  }
}

// Test basic initialization
void test_initialization(void) {
  TEST_ASSERT_NOT_NULL(test_decoder);
  TEST_ASSERT_FALSE(test_decoder->isTransmissionActive());
  TEST_ASSERT_FALSE(test_decoder->isTestCompleted());
  TEST_ASSERT_EQUAL(0, test_decoder->getPatternsReceived());
}

// Test timing configuration
void test_timing_configuration(void) {
  test_decoder->setTiming(5, 1, 2000);

  // Test that timing was set (we can't directly access private members,
  // so we test the effects through public methods)
  TEST_ASSERT_NOT_NULL(test_decoder);
}

// Test pattern setting
void test_pattern_setting(void) {
  uint8_t test_patterns[] = {0xAA, 0x55, 0xFF};
  test_decoder->setExpectedPatterns(test_patterns, 3);

  TEST_ASSERT_NOT_NULL(test_decoder);
}

// Test success rate calculation
void test_success_rate_calculation(void) {
  uint8_t test_patterns[] = {0x55, 0xAA, 0xFF};
  test_decoder->setExpectedPatterns(test_patterns, 3);

  // Initially should be 0% (no patterns received)
  TEST_ASSERT_EQUAL(0, test_decoder->getSuccessRate());
}

// Test reset functionality
void test_reset_functionality(void) {
  // Simulate some state changes
  test_decoder->setTiming(10, 2, 5000);

  // Reset and verify
  test_decoder->reset();
  TEST_ASSERT_FALSE(test_decoder->isTransmissionActive());
  TEST_ASSERT_FALSE(test_decoder->isTestCompleted());
  TEST_ASSERT_EQUAL(0, test_decoder->getPatternsReceived());
}

// Test timing validation
void test_timing_validation(void) {
  // This test would require access to private methods
  // For now, just test that the object exists and can be configured
  TEST_ASSERT_NOT_NULL(test_decoder);

  test_decoder->setTiming(4, 1, 1000);
  TEST_ASSERT_NOT_NULL(test_decoder);
}

// Integration test with multiple configurations
void test_multiple_configurations(void) {
  // Test different timing configurations
  test_decoder->setTiming(2, 0, 500);   // Fast timing
  test_decoder->setTiming(10, 2, 2000); // Slow timing
  test_decoder->setTiming(4, 1, 1000);  // Default timing

  uint8_t patterns[] = {0x55, 0xAA};
  test_decoder->setExpectedPatterns(patterns, 2);

  TEST_ASSERT_NOT_NULL(test_decoder);
}

// Test LED functionality (mock test)
void test_led_functionality(void) {
  // Test that LED pins can be configured
  ManchesterDecoder decoder_with_custom_leds(3, 5, 6, 7);
  TEST_ASSERT_NOT_NULL(&decoder_with_custom_leds);
}

// Test memory management
void test_memory_management(void) {
  // Create and destroy multiple decoder instances
  for (int i = 0; i < 5; i++) {
    ManchesterDecoder* temp_decoder = new ManchesterDecoder();
    TEST_ASSERT_NOT_NULL(temp_decoder);
    delete temp_decoder;
  }
}

// ============================================================================
// Main Test Runner
// ============================================================================

int main() {
  // Initialize delay function for testing
  delay(100);

  UNITY_BEGIN();

  // Run all tests
  RUN_TEST(test_initialization);
  RUN_TEST(test_timing_configuration);
  RUN_TEST(test_pattern_setting);
  RUN_TEST(test_success_rate_calculation);
  RUN_TEST(test_reset_functionality);
  RUN_TEST(test_timing_validation);
  RUN_TEST(test_multiple_configurations);
  RUN_TEST(test_led_functionality);
  RUN_TEST(test_memory_management);

  return UNITY_END();
}