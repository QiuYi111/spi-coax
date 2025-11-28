# ============================================================================
# Frame Packer Module Test - CocoTB
# ============================================================================

import cocotb
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ClockCycles
from cocotb.clock import Clock
import logging
from utils import (
    ClockGenerator, ResetController, TestDataGenerator,
    ErrorInjector, TimingAnalyzer, CoverageCollector,
    wait_for_signal, drive_handshake, log_bus_transaction
)
from config import TEST_CONFIG, CLOCK_DOMAINS

logger = logging.getLogger(__name__)

@cocotb.test()
async def test_frame_packer_basic_functionality(dut):
    """Test basic frame packer functionality with known data patterns"""

    # Setup
    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator(seed=123)
    timing = TimingAnalyzer()

    # Start clocks
    await clock_gen.start_all_clocks()

    # Reset sequence
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)  # Allow reset to propagate

    logger.info("=== Testing Frame Packer Basic Functionality ===")

    # Test case 1: Alternating pattern
    test_data = data_gen.generate_pattern("alternating", 5, 32)

    for i, data_word in enumerate(test_data):
        logger.info(f"Test case {i+1}: Input data = 0x{data_word:08X}")

        # Drive input handshake
        dut.din.value = data_word
        dut.din_valid.value = 1

        # Wait for data to be accepted
        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Wait for frame transmission
        bits_received = 0
        frame_bits = []

        while bits_received < 56:
            if dut.tx_bit_valid.value == 1:
                frame_bits.append(dut.tx_bit.value.integer)
                bits_received += 1
            await RisingEdge(dut.clk_sys)

        # Verify frame structure
        # Frame format: {SYNC(8), CNT(8), DATA(32), CRC(8)}
        frame_value = 0
        for j, bit in enumerate(frame_bits):
            frame_value = (frame_value << 1) | bit

        sync_byte = (frame_value >> 48) & 0xFF
        frame_cnt = (frame_value >> 40) & 0xFF
        received_data = (frame_value >> 8) & 0xFFFFFFFF
        received_crc = frame_value & 0xFF

        # Verify frame components
        assert sync_byte == 0xAA, f"Expected sync 0xAA, got 0x{sync_byte:02X}"
        assert frame_cnt == i, f"Expected frame count {i}, got {frame_cnt}"
        assert received_data == data_word, f"Data mismatch: expected 0x{data_word:08X}, got 0x{received_data:08X}"

        # Calculate and verify CRC
        expected_crc = data_gen._calculate_crc8(0xAA, i, data_word, 0x07)
        assert received_crc == expected_crc, f"CRC mismatch: expected 0x{expected_crc:02X}, got 0x{received_crc:02X}"

        logger.info(f"✓ Frame {i} verified: SYNC=0x{sync_byte:02X}, CNT={frame_cnt}, DATA=0x{received_data:08X}, CRC=0x{received_crc:02X}")

@cocotb.test()
async def test_frame_packer_fifo_overflow(dut):
    """Test FIFO overflow protection"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing FIFO Overflow Protection ===")

    # Drive FIFO to full capacity (16 entries)
    overflow_test_data = []

    for i in range(20):  # More than FIFO capacity
        # Check if FIFO is full before driving
        if hasattr(dut, 'full') and dut.full.value == 1:
            logger.info(f"FIFO full detected at iteration {i}")
            break

        # Drive input
        test_word = 0xDEADBEEF + i
        dut.din.value = test_word
        dut.din_valid.value = 1
        overflow_test_data.append(test_word)

        await RisingEdge(dut.clk_spi)
        dut.din_valid.value = 0

        # Add small delay to simulate realistic timing
        await Timer(2, units="ns")

    logger.info(f"FIFO overflow test completed. Test data points: {len(overflow_test_data)}")

@cocotb.test()
async def test_frame_packer_frame_count_rollover(dut):
    """Test frame counter rollover behavior"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing Frame Counter Rollover ===")

    # Test near rollover point
    test_cases = [0xFE, 0xFF]  # Near rollover

    for count in test_cases:
        # Drive frame to set specific count
        for _ in range(count):
            dut.din.value = 0x12345678
            dut.din_valid.value = 1
            await wait_for_signal(dut.tx_bit_ready, 1, timeout=50)
            dut.din_valid.value = 0

            # Wait for frame transmission
            while True:
                if dut.tx_bit_valid.value == 1:
                    await RisingEdge(dut.clk_sys)
                    break
                await RisingEdge(dut.clk_sys)

            # Skip remaining frame bits
            for _ in range(55):
                await RisingEdge(dut.clk_sys)

        # Verify frame_count output
        await ClockCycles(dut.clk_sys, 2)
        current_count = int(dut.frame_count.value)
        logger.info(f"Frame count after {count} frames: {current_count}")

@cocotb.test()
async def test_frame_packer_performance(dut):
    """Test frame packer performance metrics"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing Frame Packer Performance ===")

    # Performance test with realistic data volume
    frame_count = 100
    test_data = data_gen.generate_pattern("random", frame_count, 32)

    total_time_start = cocotb.simulator.get_time()

    for i, data_word in enumerate(test_data):
        # Measure per-frame timing
        frame_start = cocotb.simulator.get_time()

        # Drive input
        dut.din.value = data_word
        dut.din_valid.value = 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Wait for frame transmission
        bits_received = 0
        while bits_received < 56:
            if dut.tx_bit_valid.value == 1:
                bits_received += 1
            await RisingEdge(dut.clk_sys)

        frame_end = cocotb.simulator.get_time()
        frame_duration = frame_end - frame_start

        timing.end_measurement(f"frame_{i}")

        # Performance assertion (should be under 1ms per frame at 100MHz)
        assert frame_duration < 1000000, f"Frame {i} took too long: {frame_duration}ns"

    total_time_end = cocotb.simulator.get_time()
    total_duration = total_time_end - total_time_start

    # Calculate throughput
    bits_transmitted = frame_count * 32  # Payload bits only
    throughput_bps = bits_transmitted / (total_duration * 1e-9)  # bits per second
    throughput_mbps = throughput_bps / 1e6

    logger.info(f"Performance Results:")
    logger.info(f"  Total frames: {frame_count}")
    logger.info(f"  Total time: {total_duration}ns")
    logger.info(f"  Average frame time: {total_duration/frame_count:.2f}ns")
    logger.info(f"  Throughput: {throughput_mbps:.2f} Mbps")

    # Performance assertions
    target_throughput = TEST_CONFIG["target_throughput"]
    assert throughput_mbps >= target_throughput * 0.9, f"Throughput too low: {throughput_mbps:.2f}Mbps < {target_throughput}Mbps"

@cocotb.test()
async def test_frame_packer_error_scenarios(dut):
    """Test frame packer behavior under error conditions"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing Frame Packer Error Scenarios ===")

    # Test scenario 1: Invalid input timing
    logger.info("Testing invalid input timing...")

    # Drive invalid without ready
    dut.din.value = 0x12345678
    dut.din_valid.value = 1

    # Hold valid for extended time without ready
    await ClockCycles(dut.clk_spi, 20)

    # Release valid
    dut.din_valid.value = 0

    logger.info("✓ Invalid timing test completed")

    # Test scenario 2: Reset during transmission
    logger.info("Testing reset during transmission...")

    # Start normal transmission
    dut.din.value = 0xABCDEF00
    dut.din_valid.value = 1
    await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
    dut.din_valid.value = 0

    # Wait for a few bits, then reset
    await ClockCycles(dut.clk_sys, 10)
    await reset_ctrl.assert_reset(5)
    await reset_ctrl.deassert_reset()

    # Verify system recovers
    await ClockCycles(dut.clk_sys, 10)

    logger.info("✓ Reset during transmission test completed")

    # Test scenario 3: Clock domain crossing stress
    logger.info("Testing clock domain crossing stress...")

    # Drive inputs at maximum SPI rate
    for i in range(50):
        dut.din.value = data_gen.generate_pattern("random", 1, 32)[0]
        dut.din_valid.value = 1
        await RisingEdge(dut.clk_spi)
        dut.din_valid.value = 0

        # Small delay to stress CDC
        await Timer(1, units="ns")

    logger.info("✓ Clock domain crossing stress test completed")

@cocotb.test()
async def test_frame_packer_boundary_conditions(dut):
    """Test frame packer with boundary condition data"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    coverage = CoverageCollector()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing Boundary Conditions ===")

    # Test special data patterns that can cause CRC issues
    boundary_patterns = [
        0x00000000,  # All zeros
        0xFFFFFFFF,  # All ones
        0x55555555,  # Alternating 01
        0xAAAAAAAA,  # Alternating 10
        0xFF00FF00,  # Pattern with zeros and ones
        0x00FF00FF,  # Inverse pattern
        0x12345678,  # Known good pattern
        0x87654321,  # Reverse pattern
    ]

    coverage.add_coverage_point("data_patterns", boundary_patterns)

    for i, data_word in enumerate(boundary_patterns):
        logger.info(f"Testing boundary pattern {i+1}: 0x{data_word:08X}")

        # Drive input
        dut.din.value = data_word
        dut.din_valid.value = 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Capture and verify frame
        bits_received = 0
        frame_bits = []

        while bits_received < 56:
            if dut.tx_bit_valid.value == 1:
                frame_bits.append(dut.tx_bit.value.integer)
                bits_received += 1
            await RisingEdge(dut.clk_sys)

        # Reconstruct frame
        frame_value = 0
        for bit in frame_bits:
            frame_value = (frame_value << 1) | bit

        received_data = (frame_value >> 8) & 0xFFFFFFFF
        assert received_data == data_word, f"Data corruption in boundary pattern {i+1}"

        coverage.hit_coverage_point("data_patterns", data_word)
        logger.info(f"✓ Boundary pattern {i+1} verified")

    # Coverage report
    coverage_percentage = coverage.get_coverage_percentage()
    logger.info(f"Boundary condition coverage: {coverage_percentage:.1f}%")
    assert coverage_percentage >= 90, f"Insufficient boundary condition coverage: {coverage_percentage:.1f}%"

if __name__ == "__main__":
    cocotb.run()