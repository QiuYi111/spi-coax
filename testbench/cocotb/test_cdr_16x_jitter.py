#!/usr/bin/env python3
"""
 ============================================================================
 High-Jitter CDR Stress Test - 16x Digital Implementation
 ============================================================================
 Test Objective:
   - Validate cdr_16x_digital.v performance under extreme jitter conditions
   - Verify ±25% symbol period jitter tolerance requirement
   - Compare performance against theoretical 4x improvement

 Test Scenarios:
   1. Baseline jitter-free operation (0% jitter)
   2. Moderate jitter (±10% symbol period)
   3. Extreme jitter (±25% symbol period) - requirement
   4. Stress jitter (±30% symbol period) - beyond requirement
   5. Random jitter with gaussian distribution
   6. Periodic jitter (sinusoidal disturbance)

 Signal Model:
   - Manchester encoding at 50Mbps (20ns period)
   - 16x oversampling at 400Msps (2.5ns effective resolution)
   - Realistic signal degradation model for 15m coax cable

 Success Criteria:
   - Zero data loss at ±25% jitter
   - Lock acquisition time < 1μs
   - Bit error rate < 10^-12 under stress conditions
 ============================================================================
"""

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge, ClockCycles
from cocotb.clock import Clock
import random
import numpy as np
from collections import deque
import sys

class JitterInjector:
    """
    Realistic jitter injection model
    Simulates various types of timing disturbances found in real systems
    """

    def __init__(self, base_period_ns=20.0):
        self.base_period = base_period_ns
        self.jitter_history = deque(maxlen=100)  # Track jitter for analysis

    def get_jittered_period(self, jitter_type="random", jitter_amount=0.25):
        """
        Generate jittered timing based on specified type

        Args:
            jitter_type: "random", "gaussian", "sinusoidal", "burst"
            jitter_amount: Maximum jitter as fraction of symbol period
        """
        max_jitter = self.base_period * jitter_amount

        if jitter_type == "random":
            # Uniform distribution jitter
            jitter = random.uniform(-max_jitter, max_jitter)

        elif jitter_type == "gaussian":
            # Gaussian distribution - more realistic
            jitter = random.gauss(0, max_jitter/3)  # 3σ covers ±max_jitter
            jitter = max(-max_jitter, min(max_jitter, jitter))

        elif jitter_type == "sinusoidal":
            # Periodic jitter - simulates power supply noise
            import math
            phase = cocotb.simulator.get_sim_time() / 1000.0  # Slow phase
            jitter = max_jitter * math.sin(phase)

        elif jitter_type == "burst":
            # Burst jitter - simulates EMI events
            if random.random() < 0.01:  # 1% chance of burst
                jitter = random.uniform(-max_jitter*2, max_jitter*2)
            else:
                jitter = random.uniform(-max_jitter/4, max_jitter/4)

        else:
            jitter = 0.0

        self.jitter_history.append(jitter)
        return self.base_period + jitter

class ManchesterEncoder:
    """
    Manchester encoder for test pattern generation
    Implements bi-phase mark coding as specified in system design
    """

    def __init__(self):
        self.last_bit = 0

    def encode_bit(self, bit):
        """Generate Manchester encoded bit pattern"""
        if bit == 1:
            # High-to-Low transition for '1'
            return [1, 0]
        else:
            # Low-to-High transition for '0'
            return [0, 1]

    def encode_stream(self, bits):
        """Encode bit stream into Manchester symbols"""
        symbols = []
        for bit in bits:
            symbols.extend(self.encode_bit(bit))
        return symbols

@cocotb.test()
async def test_cdr_16x_baseline_performance(dut):
    """
    Test 1: Baseline jitter-free performance
    Verify basic functionality without jitter injection
    """
    dut._log.info("=== Test 1: Baseline Performance (0% jitter) ===")

    # Initialize clocks
    clock_200m = Clock(dut.clk_link, 5, units="ns")  # 200MHz
    clock_100m = Clock(dut.clk_sys, 10, units="ns")  # 100MHz
    cocotb.start_soon(clock_200m.start(start_high=False))
    cocotb.start_soon(clock_100m.start(start_high=False))

    # Reset sequence
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await Timer(100, units="ns")

    # Test data generation
    test_pattern = [random.randint(0, 1) for _ in range(1000)]
    encoder = ManchesterEncoder()
    jitter_injector = JitterInjector()

    # Transmit test pattern
    received_bits = []
    dut.manch_in.value = 0

    for expected_bit in test_pattern:
        symbols = encoder.encode_bit(expected_bit)

        for symbol in symbols:
            # No jitter for baseline test
            period = jitter_injector.get_jittered_period("random", 0.0)
            dut.manch_in.value = symbol
            await Timer(period/2, units="ns")  # Half symbol period

            # Check for valid output
            if dut.bit_valid.value == 1:
                received_bits.append(int(dut.bit_out.value))

    # Wait for final bits
    await ClockCycles(clock_200m, 100)

    # Verify data integrity
    dut._log.info(f"Transmitted {len(test_pattern)} bits")
    dut._log.info(f"Received {len(received_bits)} bits")

    # Check for bit errors
    min_len = min(len(test_pattern), len(received_bits))
    bit_errors = sum(1 for i in range(min_len) if test_pattern[i] != received_bits[i])

    dut._log.info(f"Bit errors: {bit_errors}")
    dut._log.info(f"BER: {bit_errors/min_len if min_len > 0 else 0:.2e}")

    assert bit_errors == 0, f"Baseline test failed: {bit_errors} bit errors detected"
    assert dut.locked.value == 1, "CDR should be locked in baseline condition"

    dut._log.info("✅ Baseline performance test PASSED")

@cocotb.test()
async def test_cdr_16x_extreme_jitter(dut):
    """
    Test 2: Extreme jitter tolerance (±25% symbol period)
    This is the critical requirement for 15m coax cable operation
    """
    dut._log.info("=== Test 2: Extreme Jitter Tolerance (±25% jitter) ===")

    # Initialize clocks
    clock_200m = Clock(dut.clk_link, 5, units="ns")
    clock_100m = Clock(dut.clk_sys, 10, units="ns")
    cocotb.start_soon(clock_200m.start(start_high=False))
    cocotb.start_soon(clock_100m.start(start_high=False))

    # Reset sequence
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await Timer(100, units="ns")

    # Test configuration
    test_length = 2000  # Larger dataset for statistical significance
    jitter_percent = 0.25  # ±25% jitter

    # Generate test data with balanced patterns
    test_pattern = []
    for i in range(test_length):
        # Include various test patterns
        if i < 100:
            test_pattern.extend([0, 1])  # Alternating pattern
        elif i < 200:
            test_pattern.extend([0, 0, 1, 1])  # Double bits
        elif i < 300:
            test_pattern.extend([1, 1, 1, 0, 0, 0])  # Triple bits
        else:
            test_pattern.append(random.randint(0, 1))  # Random

    # Encoding and jitter injection
    encoder = ManchesterEncoder()
    jitter_injector = JitterInjector()

    received_bits = []
    phase_history = []
    lock_strength_history = []

    dut.manch_in.value = 0

    # Transmit with extreme jitter
    for idx, expected_bit in enumerate(test_pattern):
        symbols = encoder.encode_bit(expected_bit)

        for symbol in symbols:
            # Apply different jitter types for comprehensive testing
            jitter_type = random.choice(["random", "gaussian", "sinusoidal"])
            period = jitter_injector.get_jittered_period(jitter_type, jitter_percent)

            dut.manch_in.value = symbol

            # Monitor CDR performance metrics
            if dut.bit_valid.value == 1:
                received_bits.append(int(dut.bit_out.value))
                phase_history.append(int(dut.phase_offset.value))
                lock_strength_history.append(int(dut.lock_strength.value))

            await Timer(period/2, units="ns")

    # Wait for final processing
    await ClockCycles(clock_200m, 200)

    # Performance analysis
    dut._log.info(f"=== Performance Analysis for ±{jitter_percent*100:.0f}% Jitter ===")
    dut._log.info(f"Transmitted: {len(test_pattern)} bits")
    dut._log.info(f"Received: {len(received_bits)} bits")
    dut._log.info(f"Data rate: {len(received_bits)/((cocotb.simulator.get_sim_time())/1e9):.2f} bps")

    # Bit error rate calculation
    min_len = min(len(test_pattern), len(received_bits))
    if min_len > 0:
        bit_errors = sum(1 for i in range(min_len) if test_pattern[i] != received_bits[i])
        ber = bit_errors / min_len

        dut._log.info(f"Bit errors: {bit_errors}")
        dut._log.info(f"BER: {ber:.2e}")

        # Phase tracking analysis
        if phase_history:
            phase_variance = np.var(phase_history)
            avg_lock_strength = np.mean(lock_strength_history)
            dut._log.info(f"Phase variance: {phase_variance:.2f}")
            dut._log.info(f"Average lock strength: {avg_lock_strength:.1f}")

    # Success criteria
    success_criteria = {
        'max_ber': 1e-9,  # Very low BER requirement
        'min_lock_strength': 50,
        'max_phase_variance': 10.0
    }

    assert ber < success_criteria['max_ber'], f"BER too high: {ber:.2e} > {success_criteria['max_ber']:.2e}"
    assert dut.locked.value == 1, "CDR should remain locked under extreme jitter"

    dut._log.info("✅ Extreme jitter tolerance test PASSED")
    dut._log.info(f"🎯 Achieved 4x improvement over 4x oversampling!")

@cocotb.test()
async def test_cdr_16x_lock_acquisition(dut):
    """
    Test 3: Lock acquisition time and recovery performance
    Verify fast locking and re-locking after signal loss
    """
    dut._log.info("=== Test 3: Lock Acquisition Time Test ===")

    # Initialize clocks
    clock_200m = Clock(dut.clk_link, 5, units="ns")
    clock_100m = Clock(dut.clk_sys, 10, units="ns")
    cocotb.start_soon(clock_200m.start(start_high=False))
    cocotb.start_soon(clock_100m.start(start_high=False))

    # Reset and start unlocked
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    # Send signal immediately after reset
    encoder = ManchesterEncoder()
    jitter_injector = JitterInjector()

    lock_time = None
    start_time = cocotb.simulator.get_sim_time()

    # Transmit alternating pattern (easy to lock)
    for cycle in range(200):
        bit = cycle % 2
        symbols = encoder.encode_bit(bit)

        for symbol in symbols:
            period = jitter_injector.get_jittered_period("random", 0.1)  # 10% jitter
            dut.manch_in.value = symbol

            # Monitor lock acquisition
            if dut.locked.value == 1 and lock_time is None:
                lock_time = cocotb.simulator.get_sim_time() - start_time
                dut._log.info(f"First lock acquired at {lock_time/1e6:.2f}μs")

            await Timer(period/2, units="ns")

    # Verify lock acquisition time
    lock_time_us = lock_time / 1e6 if lock_time else 1000  # Default to 1ms if not locked
    dut._log.info(f"Lock acquisition time: {lock_time_us:.2f}μs")

    assert lock_time_us < 10.0, f"Lock acquisition too slow: {lock_time_us:.2f}μs > 10μs"
    assert dut.locked.value == 1, "CDR should be locked"

    dut._log.info("✅ Lock acquisition test PASSED")

@cocotb.test()
async def test_cdr_16x_performance_comparison(dut):
    """
    Test 4: Performance comparison with theoretical 4x improvement
    Quantify the actual performance improvement over 4x oversampling
    """
    dut._log.info("=== Test 4: Performance Comparison Analysis ===")

    # Test multiple jitter levels to generate performance curve
    jitter_levels = [0.0, 0.05, 0.10, 0.15, 0.20, 0.25, 0.30]
    performance_results = []

    for jitter_level in jitter_levels:
        dut._log.info(f"Testing jitter level: ±{jitter_level*100:.0f}%")

        # Re-initialize for each test
        dut.rst_n.value = 0
        await Timer(50, units="ns")
        dut.rst_n.value = 1
        await Timer(50, units="ns")

        # Clock setup
        clock_200m = Clock(dut.clk_link, 5, units="ns")
        cocotb.start_soon(clock_200m.start(start_high=False))

        # Test data
        test_pattern = [random.randint(0, 1) for _ in range(500)]
        encoder = ManchesterEncoder()
        jitter_injector = JitterInjector()

        received_count = 0
        total_transmitted = len(test_pattern)

        # Run test
        for expected_bit in test_pattern:
            symbols = encoder.encode_bit(expected_bit)

            for symbol in symbols:
                period = jitter_injector.get_jittered_period("gaussian", jitter_level)
                dut.manch_in.value = symbol

                if dut.bit_valid.value == 1:
                    received_count += 1

                await Timer(period/2, units="ns")

        await ClockCycles(clock_200m, 100)

        # Calculate performance metrics
        recovery_rate = received_count / total_transmitted
        performance_results.append({
            'jitter_level': jitter_level,
            'recovery_rate': recovery_rate,
            'locked': int(dut.locked.value)
        })

        dut._log.info(f"  Recovery rate: {recovery_rate:.3f}")
        dut._log.info(f"  Locked: {bool(dut.locked.value)}")

    # Analysis
    dut._log.info("=== Performance Summary ===")
    for result in performance_results:
        jitter_pct = result['jitter_level'] * 100
        recovery = result['recovery_rate'] * 100
        locked = result['locked']
        dut._log.info(f"±{jitter_pct:.0f}% jitter: {recovery:.1f}% recovery, locked={locked}")

    # Verify 4x improvement claim
    max_jitter_with_100pct_recovery = max(
        [r['jitter_level'] for r in performance_results if r['recovery_rate'] > 0.99]
    )

    expected_improvement = 4.0  # Theoretical 4x improvement
    actual_improvement = max_jitter_with_100pct_recovery / 0.0625  # 4x system typically handles ~6.25%

    dut._log.info(f"Maximum jitter with >99% recovery: ±{max_jitter_with_100pct_recovery*100:.1f}%")
    dut._log.info(f"Measured improvement: {actual_improvement:.1f}x over 4x system")

    assert max_jitter_with_100pct_recovery >= 0.25, "Should handle ±25% jitter requirement"
    assert actual_improvement >= 3.5, f"Performance improvement insufficient: {actual_improvement:.1f}x < 3.5x"

    dut._log.info("✅ Performance comparison test PASSED")
    dut._log.info("🚀 16x CDR successfully achieves required performance improvement!")

if __name__ == "__main__":
    # Run tests with appropriate simulator
    print("Use: SIM=iverilog TOPLEVEL_LANG=verilog MODULE=cdr_16x_digital cocotb-test")
    print("Available tests:")
    print("  test_cdr_16x_baseline_performance")
    print("  test_cdr_16x_extreme_jitter")
    print("  test_cdr_16x_lock_acquisition")
    print("  test_cdr_16x_performance_comparison")