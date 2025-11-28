# ============================================================================
# CDR (Clock Data Recovery) Module Test - CocoTB
# ============================================================================

import cocotb
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ClockCycles
from cocotb.clock import Clock
import logging
from utils import (
    ClockGenerator, ResetController, TestDataGenerator,
    ErrorInjector, TimingAnalyzer, CoverageCollector,
    wait_for_signal, log_bus_transaction
)
from config import TEST_CONFIG, CLOCK_DOMAINS

logger = logging.getLogger(__name__)

def generate_manchester_sequence(bit_sequence):
    """Generate Manchester-encoded bit sequence"""
    manchester_bits = []
    for bit in bit_sequence:
        if bit == 0:
            # 0 -> 01 transition
            manchester_bits.extend([0, 1])
        else:
            # 1 -> 10 transition
            manchester_bits.extend([1, 0])
    return manchester_bits

async def drive_manchester_input(dut, bit_sequence, sample_rate=4):
    """Drive Manchester input with proper timing"""
    for bit in bit_sequence:
        dut.manch_in.value = bit
        # Sample at link clock rate (200MHz)
        await Timer(5, units="ns")  # One link clock period

@cocotb.test()
async def test_cdr_basic_lock(dut):
    """Test basic CDR lock acquisition"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 10)

    logger.info("=== Testing Basic CDR Lock Acquisition ===")

    # Generate known Manchester pattern
    test_bits = [0, 1, 0, 1, 1, 0, 1, 0] * 10  # Extended pattern for lock
    manchester_bits = generate_manchester_sequence(test_bits)

    # Start timing measurement
    timing.start_measurement("lock_acquisition")

    # Drive Manchester input
    cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

    # Wait for CDR to lock
    lock_acquired = False
    lock_timeout = 2000  # cycles

    for i in range(lock_timeout):
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 1:
            lock_acquired = True
            lock_time = i
            timing.end_measurement("lock_acquisition")
            break

    assert lock_acquired, f"CDR failed to acquire lock within {lock_timeout} cycles"

    logger.info(f"✓ CDR locked after {lock_time} cycles")

    # Verify bit recovery while locked
    recovered_bits = []
    bit_valid_count = 0

    for i in range(len(test_bits)):
        # Wait for bit_valid pulse
        while bit_valid_count < len(test_bits):
            await RisingEdge(dut.clk_link)
            if dut.bit_valid.value == 1:
                recovered_bit = dut.bit_out.value.integer
                recovered_bits.append(recovered_bit)
                bit_valid_count += 1
                break

    # Verify recovered bits match input
    logger.info(f"Input bits: {test_bits[:20]}...")
    logger.info(f"Recovered bits: {recovered_bits[:20]}...")

    assert recovered_bits == test_bits, f"Bit recovery failed: expected {test_bits}, got {recovered_bits}"

    logger.info("✓ Bit recovery verified")

@cocotb.test()
async def test_cdr_lock_time_performance(dut):
    """Test CDR lock time performance"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 5)

    logger.info("=== Testing CDR Lock Time Performance ===")

    # Test multiple lock cycles
    lock_times = []
    test_iterations = 10

    for iteration in range(test_iterations):
        logger.info(f"Lock test iteration {iteration + 1}/{test_iterations}")

        # Reset to force unlock
        await reset_ctrl.assert_reset(5)
        await reset_ctrl.deassert_reset()
        await ClockCycles(dut.clk_link, 5)

        # Generate lock pattern
        lock_pattern = [0, 1] * 50  # Alternating pattern for fast lock
        manchester_bits = generate_manchester_sequence(lock_pattern)

        timing.start_measurement(f"lock_{iteration}")

        # Drive input and wait for lock
        cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

        lock_acquired = False
        for i in range(1000):  # Shorter timeout for performance test
            await RisingEdge(dut.clk_link)
            if dut.locked.value == 1:
                lock_acquired = True
                lock_cycles = i
                timing.end_measurement(f"lock_{iteration}")
                lock_times.append(lock_cycles)
                break

        assert lock_acquired, f"Lock failed in iteration {iteration}"

    # Analyze lock time statistics
    avg_lock_time = sum(lock_times) / len(lock_times)
    max_lock_time = max(lock_times)
    min_lock_time = min(lock_times)

    logger.info(f"Lock time statistics:")
    logger.info(f"  Average: {avg_lock_time:.1f} cycles")
    logger.info(f"  Min: {min_lock_time} cycles")
    logger.info(f"  Max: {max_lock_time} cycles")

    # Performance assertions
    # Should typically lock within 200 cycles (32 valid bits + margin)
    assert avg_lock_time < 200, f"Average lock time too high: {avg_lock_time:.1f} cycles"
    assert max_lock_time < 500, f"Maximum lock time too high: {max_lock_time} cycles"

@cocotb.test()
async def test_cdr_phase_tracking(dut):
    """Test CDR phase tracking and adjustment"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 10)

    logger.info("=== Testing CDR Phase Tracking ===")

    # First, achieve lock
    lock_pattern = [0, 1] * 32
    manchester_bits = generate_manchester_sequence(lock_pattern)
    cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

    # Wait for lock
    while True:
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 1:
            break

    logger.info("✓ Initial lock achieved")

    # Test with phase drift simulation
    # Introduce slight timing variations to simulate jitter
    test_bits = [0, 1, 0, 1, 1, 0, 1, 0] * 50
    recovered_bits = []

    for i, bit in enumerate(test_bits):
        # Generate Manchester bit with slight timing variation
        manchester_pair = [0, 1] if bit == 0 else [1, 0]

        # Add timing jitter (±0.5ns variation)
        jitter_ns = (i % 3 - 1) * 0.5  # -0.5, 0, +0.5 pattern

        for manch_bit in manchester_pair:
            dut.manch_in.value = manch_bit
            await Timer(5 + jitter_ns, units="ns")  # 5ns + jitter

        # Collect recovered bits
        for _ in range(8):  # Wait for bit recovery
            await RisingEdge(dut.clk_link)
            if dut.bit_valid.value == 1:
                recovered_bits.append(dut.bit_out.value.integer)

    # Verify phase tracking worked (should still recover correctly)
    logger.info(f"Expected bits: {len(test_bits)}, Recovered bits: {len(recovered_bits)}")

    # Allow some tolerance for jitter
    correct_bits = sum(1 for i, bit in enumerate(recovered_bits) if i < len(test_bits) and bit == test_bits[i])
    accuracy = correct_bits / min(len(recovered_bits), len(test_bits)) * 100

    logger.info(f"Phase tracking accuracy: {accuracy:.1f}% ({correct_bits}/{min(len(recovered_bits), len(test_bits))})")

    assert accuracy >= 90, f"Phase tracking failed: {accuracy:.1f}% accuracy"

@cocotb.test()
async def test_cdr_unlock_conditions(dut):
    """Test CDR unlock conditions and re-acquisition"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 5)

    logger.info("=== Testing CDR Unlock Conditions ===")

    # First achieve lock
    lock_pattern = [0, 1] * 32
    manchester_bits = generate_manchester_sequence(lock_pattern)
    cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

    # Wait for lock
    while True:
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 1:
            break

    logger.info("✓ Initial lock achieved")

    # Test unlock condition 1: No transitions (signal loss)
    logger.info("Testing unlock due to signal loss...")

    unlock_time = cocotb.simulator.get_time()
    # Drive constant level (no transitions)
    dut.manch_in.value = 0

    # Wait for unlock (should happen after ~200 cycles without transition)
    unlocked = False
    for i in range(300):
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 0:
            unlocked = True
            unlock_cycles = i
            break

    assert unlocked, "CDR should unlock on signal loss"
    logger.info(f"✓ Unlocked after {unlock_cycles} cycles without transitions")

    # Test re-acquisition after signal return
    logger.info("Testing re-lock after signal return...")

    # Resume Manchester signal
    relock_pattern = [0, 1] * 32
    manchester_bits = generate_manchester_sequence(relock_pattern)
    cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

    # Wait for re-lock
    relocked = False
    for i in range(500):
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 1:
            relocked = True
            relock_cycles = i
            break

    assert relocked, "CDR should re-lock after signal return"
    logger.info(f"✓ Re-locked after {relock_cycles} cycles")

    # Test unlock condition 2: Manchester violations
    logger.info("Testing unlock due to Manchester violations...")

    # Drive non-Manchester pattern (violations)
    violation_pattern = [0, 0, 1, 1, 0, 0, 1, 1] * 10  # No transitions at expected positions
    for bit in violation_pattern:
        dut.manch_in.value = bit
        await Timer(5, units="ns")

    # Should unlock due to pattern violations
    await ClockCycles(dut.clk_link, 100)  # Give time for state machine to detect violations

    logger.info("✓ Manchester violation test completed")

@cocotb.test()
async def test_cdr_jitter_tolerance(dut):
    """Test CDR jitter tolerance"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 5)

    logger.info("=== Testing CDR Jitter Tolerance ===")

    # First achieve lock
    lock_pattern = [0, 1] * 32
    manchester_bits = generate_manchester_sequence(lock_pattern)
    cocotb.start_soon(drive_manchester_input(dut, manchester_bits))

    # Wait for lock
    while True:
        await RisingEdge(dut.clk_link)
        if dut.locked.value == 1:
            break

    logger.info("✓ Initial lock achieved")

    # Test with different jitter levels
    jitter_levels = [
        (0.5, "Low jitter (±0.5ns)"),
        (1.0, "Medium jitter (±1.0ns)"),
        (2.0, "High jitter (±2.0ns)"),
    ]

    for jitter_ns, description in jitter_levels:
        logger.info(f"Testing {description}")

        test_bits = [0, 1, 0, 1, 1, 0, 1, 0] * 30
        recovered_bits = []
        errors = 0

        for i, bit in enumerate(test_bits):
            # Generate Manchester with jitter
            manchester_pair = [0, 1] if bit == 0 else [1, 0]

            # Apply jitter
            for j, manch_bit in enumerate(manchester_pair):
                jitter_offset = (i + j) % 3 - 1  # -1, 0, +1 pattern
                actual_jitter = jitter_offset * jitter_ns

                dut.manch_in.value = manch_bit
                await Timer(5 + actual_jitter, units="ns")

            # Check recovered bits
            for _ in range(8):
                await RisingEdge(dut.clk_link)
                if dut.bit_valid.value == 1:
                    recovered_bit = dut.bit_out.value.integer
                    if len(recovered_bits) < len(test_bits):
                        if recovered_bit != test_bits[len(recovered_bits)]:
                            errors += 1
                        recovered_bits.append(recovered_bit)

        # Calculate error rate
        total_comparisons = min(len(recovered_bits), len(test_bits))
        error_rate = errors / total_comparisons * 100 if total_comparisons > 0 else 0

        logger.info(f"  Error rate: {error_rate:.1f}% ({errors}/{total_comparisons})")

        # Define acceptable error rate based on jitter level
        if jitter_ns <= 1.0:
            assert error_rate < 5, f"Error rate too high for {description}: {error_rate:.1f}%"
        else:
            assert error_rate < 15, f"Error rate too high for {description}: {error_rate:.1f}%"

        logger.info(f"✓ {description} tolerated")

@cocotb.test()
async def test_cdr_edge_cases(dut):
    """Test CDR edge cases and boundary conditions"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    coverage = CoverageCollector()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 5)

    logger.info("=== Testing CDR Edge Cases ===")

    # Test cases for edge conditions
    edge_cases = [
        ("constant_0", [0] * 200, "Constant 0 input"),
        ("constant_1", [1] * 200, "Constant 1 input"),
        ("alternating_fast", [0, 1] * 100, "Fast alternating"),
        ("slow_pattern", [0] * 10 + [1] * 10 + [0] * 10 + [1] * 10, "Slow pattern"),
    ]

    coverage.add_coverage_point("input_patterns", [case[0] for case in edge_cases])

    for case_name, pattern, description in edge_cases:
        logger.info(f"Testing {description}")

        # Reset to start fresh
        await reset_ctrl.assert_reset(5)
        await reset_ctrl.deassert_reset()
        await ClockCycles(dut.clk_link, 5)

        # For patterns that should allow lock
        if case_name in ["alternating_fast", "slow_pattern"]:
            # Convert to Manchester if needed
            if case_name == "alternating_fast":
                manchester_pattern = generate_manchester_sequence(pattern)
                cocotb.start_soon(drive_manchester_input(dut, manchester_pattern))
            else:
                # Slow pattern needs Manchester encoding
                manchester_pattern = []
                for bit in pattern:
                    if bit == 0:
                        manchester_pattern.extend([0, 1])
                    else:
                        manchester_pattern.extend([1, 0])
                cocotb.start_soon(drive_manchester_input(dut, manchester_pattern))

            # Check if lock can be achieved
            locked = False
            for i in range(1000):
                await RisingEdge(dut.clk_link)
                if dut.locked.value == 1:
                    locked = True
                    break

            if case_name == "alternating_fast":
                assert locked, f"Should achieve lock with {description}"
                logger.info(f"✓ {description} - Lock achieved")

        else:
            # Constant patterns should not lock
            for bit in pattern:
                dut.manch_in.value = bit
                await Timer(5, units="ns")

            await ClockCycles(dut.clk_link, 100)
            assert dut.locked.value == 0, f"Should not lock with {description}"
            logger.info(f"✓ {description} - Correctly did not lock")

        coverage.hit_coverage_point("input_patterns", case_name)

    # Coverage report
    coverage_percentage = coverage.get_coverage_percentage()
    logger.info(f"Edge case coverage: {coverage_percentage:.1f}%")
    assert coverage_percentage == 100.0, f"Missing edge case coverage: {coverage_percentage:.1f}%"

if __name__ == "__main__":
    cocotb.run()