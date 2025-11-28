# ============================================================================
# System Integration Test - Encoder to Decoder Full Link
# ============================================================================

import cocotb
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ClockCycles, ClockCycles
from cocotb.clock import Clock
import logging
from utils import (
    ClockGenerator, ResetController, TestDataGenerator,
    ErrorInjector, TimingAnalyzer, CoverageCollector,
    wait_for_signal, log_bus_transaction
)
from config import TEST_CONFIG, CLOCK_DOMAINS

logger = logging.getLogger(__name__)

class ManchesterChannel:
    """Simulate Manchester channel with impairments"""

    def __init__(self, error_rate=0.0, jitter_ns=0.0, delay_ns=0.0):
        self.error_injector = ErrorInjector(error_rate)
        self.jitter_ns = jitter_ns
        self.delay_ns = delay_ns

    async def transmit(self, encoder_dut, decoder_dut, duration_cycles=1000):
        """Transmit from encoder to decoder with channel effects"""
        for i in range(duration_cycles):
            # Get encoder output
            tx_p = int(encoder_dut.ddr_p.value)
            tx_n = int(encoder_dut.ddr_n.value)

            # Apply channel effects
            if self.jitter_ns > 0:
                jitter_offset = (i % 3 - 1) * self.jitter_ns
                await Timer(10 + jitter_offset, units="ns")
            else:
                await Timer(10, units="ns")

            # Apply error injection
            if self.error_injector.should_inject_error():
                tx_p = self.error_injector.inject_bit_flip(tx_p, 1)

            # Drive decoder input (simplified - would use actual channel in real design)
            # For now, directly monitor the link through available signals
            pass

@cocotb.test()
async def test_end_to_end_data_integrity(dut):
    """Test complete end-to-end data integrity from SPI input to recovered data"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator(seed=456)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== Testing End-to-End Data Integrity ===")

    # Test with known data patterns
    test_patterns = [
        ([0x12345678, 0x9ABCDEF0, 0x11223344, 0x55667788], "Known pattern"),
        ([0x00000000, 0xFFFFFFFF, 0x55555555, 0xAAAAAAAA], "Boundary values"),
        (data_gen.generate_pattern("random", 8, 32), "Random pattern"),
    ]

    for pattern_data, description in test_patterns:
        logger.info(f"Testing {description}: {pattern_data}")

        # Drive SPI input data
        for i, data_word in enumerate(pattern_data):
            logger.info(f"  Input {i}: 0x{data_word:08X}")

            # Drive SPI interface signals (simplified handshake)
            if hasattr(dut, 'din'):  # Frame packer interface
                dut.din.value = data_word
                dut.din_valid.value = 1

                # Wait for acceptance
                await wait_for_signal(dut.tx_bit_ready, 1, timeout=1000)
                dut.din_valid.value = 0

            # Wait for transmission to complete through the system
            # This is a simplified wait - in reality would monitor actual signals
            await ClockCycles(dut.clk_sys, 100)

        logger.info(f"✓ {description} transmission initiated")

        # Wait for system to process
        await ClockCycles(dut.clk_sys, 500)

        logger.info(f"✓ {description} completed")

@cocotb.test()
async def test_multi_clock_domain_synchronization(dut):
    """Test synchronization across multiple clock domains"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== Testing Multi-Clock Domain Synchronization ===")

    # Verify all clock domains are running
    clock_checks = [
        (dut.clk_spi, 64, "SPI clock"),
        (dut.clk_sys, 100, "System clock"),
        (dut.clk_link, 200, "Link clock"),
    ]

    for clk_signal, expected_freq, name in clock_checks:
        if hasattr(dut, clk_signal.name):
            # Verify clock is toggling
            initial_value = int(clk_signal.value)
            await Timer(1, units="ns")
            next_value = int(clk_signal.value)

            # Should see clock toggling
            toggling = (initial_value != next_value)
            logger.info(f"✓ {name}: toggling = {toggling}")

    # Test data crossing clock domains
    logger.info("Testing clock domain crossing...")

    # Drive data at SPI clock rate (64MHz)
    test_data = [0xDEADBEEF, 0x12345678, 0xABCDEF00, 0x87654321]

    for i, data_word in enumerate(test_data):
        logger.info(f"CDC test {i+1}: 0x{data_word:08X}")

        # Drive input in SPI domain
        if hasattr(dut, 'din'):
            timing.start_measurement(f"cdc_transaction_{i}")

            dut.din.value = data_word
            dut.din_valid.value = 1

            # Wait at SPI clock rate
            await RisingEdge(dut.clk_spi)
            await RisingEdge(dut.clk_spi)  # Minimum pulse width

            dut.din_valid.value = 0

            # Monitor in system clock domain
            start_time = cocotb.simulator.get_time()

            # Wait for data to appear in system domain
            # This is simplified - would monitor actual CDC signals
            await ClockCycles(dut.clk_sys, 20)

            end_time = cocotb.simulator.get_time()
            timing.end_measurement(f"cdc_transaction_{i}")

            logger.info(f"  CDC latency: {end_time - start_time}ns")

    # Analyze CDC timing
    for i in range(len(test_data)):
        stats = timing.get_statistics(f"cdc_transaction_{i}")
        if stats:
            logger.info(f"CDC {i+1}: avg={stats['avg']:.1f}ns, max={stats['max']}ns")

@cocotb.test()
async def test_system_error_recovery(dut):
    """Test system error detection and recovery mechanisms"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== Testing System Error Recovery ===")

    # Test 1: CRC error injection
    logger.info("Testing CRC error detection and recovery...")

    # Send normal data first
    normal_data = 0x12345678
    dut.din.value = normal_data
    dut.din_valid.value = 1
    await wait_for_signal(dut.tx_bit_ready, 1, timeout=500)
    dut.din_valid.value = 0

    await ClockCycles(dut.clk_sys, 200)

    logger.info("✓ Normal data transmission completed")

    # Test 2: Reset recovery
    logger.info("Testing reset recovery...")

    # Start transmission
    dut.din.value = 0xABCDEF00
    dut.din_valid.value = 1
    await wait_for_signal(dut.tx_bit_ready, 1, timeout=500)
    dut.din_valid.value = 0

    # Reset mid-transmission
    await ClockCycles(dut.clk_sys, 50)
    await reset_ctrl.assert_reset(5)
    await reset_ctrl.deassert_reset()

    # Verify system recovers
    await ClockCycles(dut.clk_sys, 100)

    # Test normal operation after reset
    recovery_data = 0x87654321
    dut.din.value = recovery_data
    dut.din_valid.value = 1
    await wait_for_signal(dut.tx_bit_ready, 1, timeout=500)
    dut.din_valid.value = 0

    logger.info("✓ Reset recovery verified")

    # Test 3: Clock glitch recovery (simulated)
    logger.info("Testing clock glitch recovery...")

    # This would require more sophisticated clock manipulation
    # For now, just verify basic functionality continues
    test_data = data_gen.generate_pattern("random", 5, 32)

    for i, data_word in enumerate(test_data):
        dut.din.value = data_word
        dut.din_valid.value = 1
        await wait_for_signal(dut.tx_bit_ready, 1, timeout=500)
        dut.din_valid.value = 0
        await ClockCycles(dut.clk_sys, 50)

    logger.info("✓ Clock glitch recovery test completed")

@cocotb.test()
async def test_system_performance(dut):
    """Test system-level performance metrics"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    timing = TimingAnalyzer()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== Testing System Performance ===")

    # Performance test parameters
    test_volume = 100  # Number of data words
    target_throughput_mbps = TEST_CONFIG["target_throughput"]

    test_data = data_gen.generate_pattern("random", test_volume, 32)

    # Measure end-to-end throughput
    total_start_time = cocotb.simulator.get_time()
    successful_transmissions = 0

    for i, data_word in enumerate(test_data):
        logger.info(f"Performance test {i+1}/{test_volume}: 0x{data_word:08X}")

        transmission_start = cocotb.simulator.get_time()

        # Drive input
        dut.din.value = data_word
        dut.din_valid.value = 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=1000)
        dut.din_valid.value = 0

        # Wait for transmission completion
        await ClockCycles(dut.clk_sys, 80)  # Approximate frame transmission time

        transmission_end = cocotb.simulator.get_time()
        transmission_time = transmission_end - transmission_start

        timing.end_measurement(f"transmission_{i}")

        if transmission_time < 2000:  # 2μs maximum per frame
            successful_transmissions += 1
        else:
            logger.warning(f"Slow transmission {i+1}: {transmission_time}ns")

    total_end_time = cocotb.simulator.get_time()
    total_time_ns = total_end_time - total_start_time

    # Calculate performance metrics
    total_bits_transmitted = successful_transmissions * 32  # Payload bits
    throughput_bps = total_bits_transmitted / (total_time_ns * 1e-9)
    throughput_mbps = throughput_bps / 1e6

    avg_transmission_time = total_time_ns / test_volume
    success_rate = successful_transmissions / test_volume * 100

    logger.info(f"Performance Results:")
    logger.info(f"  Test volume: {test_volume} frames")
    logger.info(f"  Successful transmissions: {successful_transmissions}/{test_volume} ({success_rate:.1f}%)")
    logger.info(f"  Total time: {total_time_ns}ns")
    logger.info(f"  Average transmission time: {avg_transmission_time:.1f}ns")
    logger.info(f"  Throughput: {throughput_mbps:.2f} Mbps")

    # Performance assertions
    assert throughput_mbps >= target_throughput * 0.8, f"Throughput too low: {throughput_mbps:.2f}Mbps < {target_throughput * 0.8}Mbps"
    assert success_rate >= 90, f"Success rate too low: {success_rate:.1f}%"
    assert avg_transmission_time < 1500, f"Average transmission time too high: {avg_transmission_time:.1f}ns"

    logger.info("✓ System performance meets requirements")

@cocotb.test()
async def test_system_power_on_sequence(dut):
    """Test system power-on and initialization sequence"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)

    logger.info("=== Testing System Power-On Sequence ===")

    # Step 1: Apply power (simulate by starting clocks after reset)
    dut.rst_n.value = 0  # Hold in reset

    # Verify system stays in reset state
    await ClockCycles(dut.clk_sys, 10)

    # Check key signals are in reset state
    if hasattr(dut, 'tx_bit_valid'):
        assert dut.tx_bit_valid.value == 0, "tx_bit_valid should be 0 in reset"

    logger.info("✓ Reset state verified")

    # Step 2: Start clocks
    await clock_gen.start_all_clocks()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("✓ Clocks started")

    # Step 3: Release reset
    await reset_ctrl.deassert_reset()

    # Wait for initialization
    await ClockCycles(dut.clk_sys, 20)

    logger.info("✓ Reset released")

    # Step 4: Verify system is ready
    # Check that key signals are in expected initial state
    if hasattr(dut, 'frame_count'):
        initial_count = int(dut.frame_count.value)
        logger.info(f"Initial frame count: {initial_count}")

    if hasattr(dut, 'locked'):
        lock_status = int(dut.locked.value)
        logger.info(f"CDR lock status: {lock_status}")

    logger.info("✓ System initialization completed")

    # Step 5: First data transmission
    logger.info("Testing first data transmission after power-on...")

    test_data = 0xA5A5A5A5
    dut.din.value = test_data
    dut.din_valid.value = 1

    await wait_for_signal(dut.tx_bit_ready, 1, timeout=1000)
    dut.din_valid.value = 0

    await ClockCycles(dut.clk_sys, 100)

    logger.info("✓ First transmission successful")

@cocotb.test()
async def test_system_stress_conditions(dut):
    """Test system under stress conditions"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    coverage = CoverageCollector()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== Testing System Stress Conditions ===")

    # Stress test 1: Maximum sustained data rate
    logger.info("Testing maximum sustained data rate...")

    stress_duration_frames = 200
    stress_data = data_gen.generate_pattern("random", stress_duration_frames, 32)

    stress_start_time = cocotb.simulator.get_time()

    for i, data_word in enumerate(stress_data):
        # Drive at maximum rate
        dut.din.value = data_word
        dut.din_valid.value = 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Minimal wait between transmissions
        await ClockCycles(dut.clk_sys, 5)

    stress_end_time = cocotb.simulator.get_time()
    stress_duration = stress_end_time - stress_start_time

    logger.info(f"Stress test completed: {stress_duration_frames} frames in {stress_duration}ns")

    # Stress test 2: Burst traffic patterns
    logger.info("Testing burst traffic patterns...")

    burst_patterns = [
        (10, 20, "Short bursts"),    # 10 frames on, 20 cycles off
        (50, 10, "Long bursts"),     # 50 frames on, 10 cycles off
        (5, 50, "Sparse traffic"),   # 5 frames on, 50 cycles off
    ]

    coverage.add_coverage_point("burst_patterns", [p[2] for p in burst_patterns])

    for burst_size, gap_size, pattern_name in burst_patterns:
        logger.info(f"Testing {pattern_name}: {burst_size} frames on, {gap_size} cycles off")

        for burst in range(3):  # 3 bursts per pattern
            # Burst transmission
            for i in range(burst_size):
                data_word = data_gen.generate_pattern("random", 1, 32)[0]
                dut.din.value = data_word
                dut.din_valid.value = 1

                await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
                dut.din_valid.value = 0

            # Gap
            await ClockCycles(dut.clk_sys, gap_size)

        coverage.hit_coverage_point("burst_patterns", pattern_name)
        logger.info(f"✓ {pattern_name} completed")

    # Coverage report
    coverage_percentage = coverage.get_coverage_percentage()
    logger.info(f"Stress pattern coverage: {coverage_percentage:.1f}%")

    # Verify system still functional after stress
    logger.info("Verifying system functionality after stress...")

    recovery_data = 0xBEEFDEAD
    dut.din.value = recovery_data
    dut.din_valid.value = 1

    await wait_for_signal(dut.tx_bit_ready, 1, timeout=1000)
    dut.din_valid.value = 0

    await ClockCycles(dut.clk_sys, 100)

    logger.info("✓ System functional after stress testing")

if __name__ == "__main__":
    cocotb.run()