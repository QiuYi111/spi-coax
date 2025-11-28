# ============================================================================
# Performance and Timing Verification Test Suite
# ============================================================================

import cocotb
from cocotb.triggers import RisingEdge, FallingEdge, Timer, ClockCycles
from cocotb.clock import Clock
import logging
import statistics
from utils import (
    ClockGenerator, ResetController, TestDataGenerator,
    ErrorInjector, TimingAnalyzer, CoverageCollector,
    wait_for_signal, log_bus_transaction
)
from config import TEST_CONFIG, CLOCK_DOMAINS

logger = logging.getLogger(__name__)

class TimingMeasurement:
    """Specialized timing measurement class for performance testing"""

    def __init__(self):
        self.measurements = {}
        self.histogram_bins = {}
        self.threshold_violations = []

    def start_measurement(self, name: str):
        """Start timing measurement"""
        if name not in self.measurements:
            self.measurements[name] = []
        self.measurements[name].append({
            'start': cocotb.simulator.get_time(),
            'end': None,
            'duration': None
        })

    def end_measurement(self, name: str):
        """End timing measurement"""
        if name in self.measurements and self.measurements[name]:
            for measurement in reversed(self.measurements[name]):
                if measurement['end'] is None:
                    measurement['end'] = cocotb.simulator.get_time()
                    measurement['duration'] = measurement['end'] - measurement['start']
                    break

    def get_durations(self, name: str):
        """Get all duration measurements for a given name"""
        if name not in self.measurements:
            return []
        return [m['duration'] for m in self.measurements[name] if m['duration'] is not None]

    def get_statistics(self, name: str):
        """Get detailed statistics for measurements"""
        durations = self.get_durations(name)
        if not durations:
            return {}

        return {
            'count': len(durations),
            'min': min(durations),
            'max': max(durations),
            'mean': statistics.mean(durations),
            'median': statistics.median(durations),
            'stdev': statistics.stdev(durations) if len(durations) > 1 else 0,
            'p95': statistics.quantiles(durations, n=20)[18] if len(durations) > 20 else max(durations),
            'p99': statistics.quantiles(durations, n=100)[98] if len(durations) > 100 else max(durations)
        }

    def check_threshold(self, name: str, threshold_ns: float):
        """Check if measurements exceed threshold"""
        durations = self.get_durations(name)
        violations = []

        for i, duration in enumerate(durations):
            if duration > threshold_ns:
                violations.append({
                    'index': i,
                    'duration': duration,
                    'violation': duration - threshold_ns
                })

        self.threshold_violations.extend(violations)
        return violations

@cocotb.test()
async def test_frame_packer_throughput(dut):
    """Test frame packer throughput under maximum load"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    timing = TimingMeasurement()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 10)

    logger.info("=== Testing Frame Packer Throughput ===")

    # Test parameters
    test_duration_frames = 500
    target_frame_rate = 446.4  # kHz (matches SPI rate)
    frame_period_ns = 1000 / target_frame_rate  # ~2240ns per frame

    logger.info(f"Target: {target_frame_rate:.1f} kHz frame rate ({frame_period_ns:.1f}ns per frame)")

    test_data = data_gen.generate_pattern("random", test_duration_frames, 32)

    throughput_start = cocotb.simulator.get_time()

    for i, data_word in enumerate(test_data):
        timing.start_measurement(f"frame_{i}")

        # Drive input at maximum rate
        dut.din.value = data_word
        dut.din_valid.value = 1

        # Wait for acceptance
        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Wait for frame transmission completion
        bits_sent = 0
        while bits_sent < 56:
            if dut.tx_bit_valid.value == 1:
                bits_sent += 1
            await RisingEdge(dut.clk_sys)

        timing.end_measurement(f"frame_{i}")

    throughput_end = cocotb.simulator.get_time()

    # Calculate throughput metrics
    total_time_ns = throughput_end - throughput_start
    actual_frame_rate = test_duration_frames / (total_time_ns * 1e-6)  # kHz
    data_throughput_mbps = (test_duration_frames * 32) / (total_time_ns * 1e-9) / 1e6

    # Frame timing statistics
    frame_durations = [d for measurements in timing.measurements.values()
                       for m in measurements if m['duration'] for d in [m['duration']]]

    if frame_durations:
        frame_stats = {
            'avg': statistics.mean(frame_durations),
            'min': min(frame_durations),
            'max': max(frame_durations),
            'stdev': statistics.stdev(frame_durations) if len(frame_durations) > 1 else 0
        }

        logger.info(f"Frame Timing Statistics:")
        logger.info(f"  Average: {frame_stats['avg']:.1f}ns")
        logger.info(f"  Min: {frame_stats['min']:.1f}ns")
        logger.info(f"  Max: {frame_stats['max']:.1f}ns")
        logger.info(f"  Std Dev: {frame_stats['stdev']:.1f}ns")

    logger.info(f"Throughput Results:")
    logger.info(f"  Frames transmitted: {test_duration_frames}")
    logger.info(f"  Total time: {total_time_ns}ns")
    logger.info(f"  Frame rate: {actual_frame_rate:.1f} kHz")
    logger.info(f"  Data throughput: {data_throughput_mbps:.2f} Mbps")

    # Performance assertions
    assert actual_frame_rate >= target_frame_rate * 0.95, f"Frame rate too low: {actual_frame_rate:.1f}kHz < {target_frame_rate * 0.95:.1f}kHz"
    assert data_throughput_mbps >= 20, f"Data throughput too low: {data_throughput_mbps:.2f}Mbps"

    # Check timing consistency
    if frame_durations:
        assert frame_stats['stdev'] < frame_stats['avg'] * 0.1, f"Frame timing too variable: {frame_stats['stdev']:.1f}ns"

@cocotb.test()
async def test_manchester_encoder_timing_accuracy(dut):
    """Test Manchester encoder timing accuracy and jitter"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingMeasurement()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 5)

    logger.info("=== Testing Manchester Encoder Timing Accuracy ===")

    dut.tx_en.value = 1

    # Test timing specifications
    expected_bit_period_ns = 40.0  # 4 cycles at 100MHz
    expected_half_period_ns = 20.0  # Half bit period
    timing_tolerance_ns = 2.0  # ±2ns tolerance

    test_bits = [0, 1] * 100  # Extended test pattern

    transition_times = []
    bit_periods = []

    for i, bit_value in enumerate(test_bits):
        logger.info(f"Testing bit {i+1}/{len(test_bits)}: {bit_value}")

        timing.start_measurement(f"bit_{i}")

        dut.bit_in.value = bit_value
        dut.bit_valid.value = 1

        await wait_for_signal(dut.bit_ready, 1, timeout=50)
        dut.bit_valid.value = 0

        # Capture detailed timing
        ddr_samples = []
        sample_times = []

        for j in range(8):  # 4 cycles * 2 samples
            ddr_samples.append(dut.ddr_p.value.integer)
            sample_times.append(cocotb.simulator.get_time())
            await RisingEdge(dut.clk_sys)

        timing.end_measurement(f"bit_{i}")

        # Analyze transition timing
        first_value = ddr_samples[0]
        for j in range(1, len(ddr_samples)):
            if ddr_samples[j] != first_value:
                transition_time = sample_times[j] - sample_times[0]
                transition_times.append(transition_time)
                break

        # Calculate bit period
        bit_start = sample_times[0]
        bit_end = sample_times[-1]
        bit_period = bit_end - bit_start
        bit_periods.append(bit_period)

    # Analyze timing statistics
    if transition_times:
        transition_stats = {
            'avg': statistics.mean(transition_times),
            'min': min(transition_times),
            'max': max(transition_times),
            'stdev': statistics.stdev(transition_times) if len(transition_times) > 1 else 0
        }

        logger.info(f"Transition Timing Statistics:")
        logger.info(f"  Average: {transition_stats['avg']:.1f}ns")
        logger.info(f"  Expected: {expected_half_period_ns:.1f}ns")
        logger.info(f"  Error: {abs(transition_stats['avg'] - expected_half_period_ns):.1f}ns")
        logger.info(f"  Jitter (σ): {transition_stats['stdev']:.2f}ns")

        # Timing assertions
        assert abs(transition_stats['avg'] - expected_half_period_ns) < timing_tolerance_ns, \
            f"Transition timing out of spec: {transition_stats['avg']:.1f}ns ± {timing_tolerance_ns}ns"
        assert transition_stats['stdev'] < 1.0, f"Transition jitter too high: {transition_stats['stdev']:.2f}ns"

    if bit_periods:
        period_stats = {
            'avg': statistics.mean(bit_periods),
            'min': min(bit_periods),
            'max': max(bit_periods),
            'stdev': statistics.stdev(bit_periods) if len(bit_periods) > 1 else 0
        }

        logger.info(f"Bit Period Statistics:")
        logger.info(f"  Average: {period_stats['avg']:.1f}ns")
        logger.info(f"  Expected: {expected_bit_period_ns:.1f}ns")
        logger.info(f"  Error: {abs(period_stats['avg'] - expected_bit_period_ns):.1f}ns")
        logger.info(f"  Jitter (σ): {period_stats['stdev']:.2f}ns")

        assert abs(period_stats['avg'] - expected_bit_period_ns) < timing_tolerance_ns * 2, \
            f"Bit period out of spec: {period_stats['avg']:.1f}ns ± {timing_tolerance_ns * 2}ns"

@cocotb.test()
async def test_cdr_lock_time_characterization(dut):
    """Characterize CDR lock time under various conditions"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingMeasurement()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 5)

    logger.info("=== CDR Lock Time Characterization ===")

    # Test lock time under different input patterns
    lock_patterns = [
        ("alternating", [0, 1] * 50, "Fastest lock pattern"),
        ("pseudo_random", [0, 1, 1, 0, 1, 0, 0, 1] * 25, "Good transition density"),
        ("sparse", [0] * 10 + [1] + [0] * 10 + [1] * 30, "Sparse transitions"),
    ]

    from utils import generate_manchester_sequence

    lock_times = {}

    for pattern_name, pattern_bits, description in lock_patterns:
        logger.info(f"Testing {description}")

        pattern_lock_times = []
        test_iterations = 20

        for iteration in range(test_iterations):
            # Reset to force unlock
            await reset_ctrl.assert_reset(5)
            await reset_ctrl.deassert_reset()
            await ClockCycles(dut.clk_link, 5)

            # Generate Manchester pattern
            manchester_bits = generate_manchester_sequence(pattern_bits)

            timing.start_measurement(f"lock_{pattern_name}_{iteration}")

            # Drive Manchester input
            cocotb.start_soon(generate_manchester_sequence(manchester_bits))

            # Wait for lock
            for i in range(1000):
                await RisingEdge(dut.clk_link)
                if dut.locked.value == 1:
                    timing.end_measurement(f"lock_{pattern_name}_{iteration}")
                    lock_cycles = i
                    pattern_lock_times.append(lock_cycles)
                    break
            else:
                logger.warning(f"Lock failed for {description}, iteration {iteration}")
                pattern_lock_times.append(1000)  # Max timeout

        # Calculate statistics for this pattern
        if pattern_lock_times:
            stats = {
                'mean': statistics.mean(pattern_lock_times),
                'min': min(pattern_lock_times),
                'max': max(pattern_lock_times),
                'stdev': statistics.stdev(pattern_lock_times) if len(pattern_lock_times) > 1 else 0
            }

            lock_times[pattern_name] = stats

            logger.info(f"{description} Lock Time Statistics:")
            logger.info(f"  Mean: {stats['mean']:.1f} cycles")
            logger.info(f"  Min: {stats['min']} cycles")
            logger.info(f"  Max: {stats['max']} cycles")
            logger.info(f"  Std Dev: {stats['stdev']:.1f} cycles")

            # Lock time assertions
            assert stats['mean'] < 200, f"Mean lock time too high for {description}: {stats['mean']:.1f} cycles"
            assert stats['max'] < 500, f"Max lock time too high for {description}: {stats['max']} cycles"

    # Compare patterns
    if len(lock_times) >= 2:
        fastest_pattern = min(lock_times.items(), key=lambda x: x[1]['mean'])
        slowest_pattern = max(lock_times.items(), key=lambda x: x[1]['mean'])

        logger.info(f"Fastest locking pattern: {fastest_pattern[0]} ({fastest_pattern[1]['mean']:.1f} cycles)")
        logger.info(f"Slowest locking pattern: {slowest_pattern[0]} ({slowest_pattern[1]['mean']:.1f} cycles)")

@cocotb.test()
async def test_system_latency_analysis(dut):
    """Analyze end-to-end system latency"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()
    timing = TimingMeasurement()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 20)

    logger.info("=== System Latency Analysis ===")

    # Test parameters
    test_samples = 100
    latency_samples = []

    target_max_latency_ns = TEST_CONFIG["max_latency_ns"]

    test_data = data_gen.generate_pattern("random", test_samples, 32)

    for i, data_word in enumerate(test_data):
        logger.info(f"Latency test {i+1}/{test_samples}: 0x{data_word:08X}")

        # Mark input time
        input_time = cocotb.simulator.get_time()

        # Drive input
        dut.din.value = data_word
        dut.din_valid.value = 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=500)
        dut.din_valid.value = 0

        # Wait for complete transmission
        bits_sent = 0
        while bits_sent < 56:
            if dut.tx_bit_valid.value == 1:
                bits_sent += 1
            await RisingEdge(dut.clk_sys)

        # Mark output time (end of transmission)
        output_time = cocotb.simulator.get_time()
        latency = output_time - input_time
        latency_samples.append(latency)

        timing.end_measurement(f"latency_{i}")

    # Analyze latency statistics
    if latency_samples:
        latency_stats = {
            'mean': statistics.mean(latency_samples),
            'min': min(latency_samples),
            'max': max(latency_samples),
            'median': statistics.median(latency_samples),
            'stdev': statistics.stdev(latency_samples) if len(latency_samples) > 1 else 0,
            'p95': statistics.quantiles(latency_samples, n=20)[18] if len(latency_samples) > 20 else max(latency_samples),
            'p99': statistics.quantiles(latency_samples, n=100)[98] if len(latency_samples) > 100 else max(latency_samples)
        }

        logger.info(f"System Latency Statistics:")
        logger.info(f"  Mean: {latency_stats['mean']:.1f}ns")
        logger.info(f"  Median: {latency_stats['median']:.1f}ns")
        logger.info(f"  Min: {latency_stats['min']:.1f}ns")
        logger.info(f"  Max: {latency_stats['max']:.1f}ns")
        logger.info(f"  Std Dev: {latency_stats['stdev']:.1f}ns")
        logger.info(f"  95th percentile: {latency_stats['p95']:.1f}ns")
        logger.info(f"  99th percentile: {latency_stats['p99']:.1f}ns")

        # Latency assertions
        assert latency_stats['mean'] < target_max_latency_ns, f"Mean latency too high: {latency_stats['mean']:.1f}ns"
        assert latency_stats['max'] < target_max_latency_ns * 2, f"Max latency too high: {latency_stats['max']:.1f}ns"
        assert latency_stats['p95'] < target_max_latency_ns * 1.5, f"95th percentile latency too high: {latency_stats['p95']:.1f}ns"
        assert latency_stats['stdev'] < latency_stats['mean'] * 0.2, f"Latency variation too high: {latency_stats['stdev']:.1f}ns"

@cocotb.test()
async def test_jitter_tolerance_characterization(dut):
    """Characterize system jitter tolerance"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    timing = TimingMeasurement()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_link, 10)

    logger.info("=== Jitter Tolerance Characterization ===")

    # Test with increasing jitter levels
    jitter_levels_ns = [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]
    test_bits = [0, 1] * 50

    for jitter_ns in jitter_levels_ns:
        logger.info(f"Testing jitter tolerance at ±{jitter_ns}ns")

        error_count = 0
        total_bits = 0

        # Achieve lock first
        from utils import generate_manchester_sequence
        lock_pattern = [0, 1] * 20
        manchester_lock = generate_manchester_sequence(lock_pattern)

        # Drive lock pattern
        for bit in manchester_lock:
            dut.manch_in.value = bit
            await Timer(5, units="ns")  # 200MHz period

        # Wait for lock
        for i in range(500):
            await RisingEdge(dut.clk_link)
            if dut.locked.value == 1:
                break

        if dut.locked.value != 1:
            logger.warning(f"Failed to achieve lock at jitter level {jitter_ns}ns")
            continue

        # Test with jitter
        manchester_bits = generate_manchester_sequence(test_bits)
        recovered_bits = []

        for i, bit in enumerate(manchester_bits):
            # Add jitter to timing
            jitter_offset = (i % 3 - 1) * jitter_ns  # -jitter, 0, +jitter pattern

            dut.manch_in.value = bit
            await Timer(5 + jitter_offset, units="ns")

            # Check for recovered bit
            if dut.bit_valid.value == 1:
                recovered_bit = dut.bit_out.value.integer
                recovered_bits.append(recovered_bit)
                total_bits += 1

        # Calculate error rate
        expected_bits = test_bits[:len(recovered_bits)]
        errors = sum(1 for i, bit in enumerate(recovered_bits) if i < len(expected_bits) and bit != expected_bits[i])

        if total_bits > 0:
            error_rate = (errors / total_bits) * 100
            logger.info(f"  Jitter ±{jitter_ns}ns: Error rate = {error_rate:.1f}% ({errors}/{total_bits})")

            # Jitter tolerance assertion
            if jitter_ns <= 2.0:
                assert error_rate < 10, f"Error rate too high at jitter ±{jitter_ns}ns: {error_rate:.1f}%"
            elif jitter_ns <= 3.0:
                assert error_rate < 25, f"Error rate too high at jitter ±{jitter_ns}ns: {error_rate:.1f}%"

@cocotb.test()
async def test_power_consumption_estimation(dut):
    """Estimate power consumption through activity-based analysis"""

    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)
    data_gen = TestDataGenerator()

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()
    await ClockCycles(dut.clk_sys, 10)

    logger.info("=== Power Consumption Estimation ===")

    # Activity-based power estimation
    test_duration_cycles = 1000
    activity_counts = {
        'clock_transitions': 0,
        'data_transitions': 0,
        'output_transitions': 0
    }

    test_data = data_gen.generate_pattern("random", test_duration_cycles // 100, 32)

    for i, data_word in enumerate(test_data):
        # Drive input
        previous_data = dut.din.value.integer if hasattr(dut, 'din') else 0
        dut.din.value = data_word
        dut.din_valid.value = 1

        # Count data transitions
        if previous_data != data_word:
            activity_counts['data_transitions'] += 1

        await wait_for_signal(dut.tx_bit_ready, 1, timeout=100)
        dut.din_valid.value = 0

        # Monitor activity during transmission
        previous_tx_bit = 0
        for j in range(56):
            if hasattr(dut, 'tx_bit') and dut.tx_bit_valid.value == 1:
                current_tx_bit = dut.tx_bit.value.integer
                if current_tx_bit != previous_tx_bit:
                    activity_counts['output_transitions'] += 1
                    previous_tx_bit = current_tx_bit

            await RisingEdge(dut.clk_sys)
            activity_counts['clock_transitions'] += 1

    # Estimate power consumption (simplified model)
    # Power = α * C * V² * f where α is activity factor
    voltage = 3.3  # Assume 3.3V supply
    clock_freq_mhz = 100  # System clock frequency

    # Simplified switching capacitance estimates
    c_data = 1e-12  # 1pF data switching
    c_clock = 2e-12  # 2pF clock switching
    c_output = 0.5e-12  # 0.5pF output switching

    total_time_s = test_duration_cycles / (clock_freq_mhz * 1e6)

    # Calculate activity factors
    activity_data = activity_counts['data_transitions'] / test_duration_cycles
    activity_output = activity_counts['output_transitions'] / (test_duration_cycles * 4)  # 4x output rate

    # Power calculations (mW)
    power_data = activity_data * c_data * voltage**2 * clock_freq_mhz * 1e6 * 1e3
    power_clock = c_clock * voltage**2 * clock_freq_mhz * 1e6 * 1e3  # Clock always toggles
    power_output = activity_output * c_output * voltage**2 * clock_freq_mhz * 4 * 1e6 * 1e3

    total_power = power_data + power_clock + power_output

    logger.info(f"Activity Analysis:")
    logger.info(f"  Clock transitions: {activity_counts['clock_transitions']}")
    logger.info(f"  Data transitions: {activity_counts['data_transitions']}")
    logger.info(f"  Output transitions: {activity_counts['output_transitions']}")

    logger.info(f"Power Estimation:")
    logger.info(f"  Data switching power: {power_data:.3f} mW")
    logger.info(f"  Clock power: {power_clock:.3f} mW")
    logger.info(f"  Output switching power: {power_output:.3f} mW")
    logger.info(f"  Total estimated power: {total_power:.3f} mW")

    # Power assertion (reasonable estimate for FPGA design)
    assert total_power < 100, f"Estimated power too high: {total_power:.3f} mW"

if __name__ == "__main__":
    cocotb.run()