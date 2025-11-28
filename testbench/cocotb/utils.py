# ============================================================================
# CocoTB Test Utilities
# ============================================================================

import random
import struct
import logging
from typing import List, Tuple, Dict, Any
# In CocoTB 2.0+, BinaryValue is replaced by direct value handling
# Remove BinaryValue import as it's no longer available

from cocotb.triggers import Timer, RisingEdge, FallingEdge, ClockCycles
from cocotb.clock import Clock

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class ClockGenerator:
    """Multi-domain clock generator with configurable parameters"""

    def __init__(self, dut, config=None):
        self.dut = dut
        self.config = config or {}
        self.clocks = {}

    async def start_all_clocks(self):
        """Start all clock domains"""
        from .config import CLOCK_DOMAINS

        for domain_name, domain_config in CLOCK_DOMAINS.items():
            clock_name = domain_config["name"]
            if hasattr(self.dut, clock_name):
                clk = getattr(self.dut, clock_name)
                period_ns = domain_config["period_ns"]

                clock = Clock(clk, period_ns, units="ns")
                self.clocks[domain_name] = clock
                cocotb.start_soon(clock.start())
                logger.info(f"Started {domain_name} clock: {period_ns}ns period")

    async def stop_all_clocks(self):
        """Stop all clocks"""
        for clock in self.clocks.values():
            clock.stop()

class ResetController:
    """Reset sequence controller"""

    def __init__(self, dut, reset_name="rst_n", active_low=True):
        self.dut = dut
        self.reset_name = reset_name
        self.active_low = active_low

    async def assert_reset(self, duration_cycles=5):
        """Assert reset for specified cycles"""
        reset_signal = getattr(self.dut, self.reset_name)

        if self.active_low:
            reset_signal.value = 0
        else:
            reset_signal.value = 1

        await Timer(duration_cycles * 10, units="ns")  # Default to sys clock

    async def deassert_reset(self):
        """Deassert reset"""
        reset_signal = getattr(self.dut, self.reset_name)

        if self.active_low:
            reset_signal.value = 1
        else:
            reset_signal.value = 0

class TestDataGenerator:
    """Generate test data patterns for various scenarios"""

    def __init__(self, seed=None):
        self.seed = seed or 42
        random.seed(self.seed)

    def generate_pattern(self, pattern_type: str, count: int, width: int = 32) -> List[int]:
        """Generate data pattern"""
        patterns = []

        if pattern_type == "alternating":
            value = 0xAAAAAAAA
            for _ in range(count):
                patterns.append(value & ((1 << width) - 1))
                value = ~value

        elif pattern_type == "walking_ones":
            for i in range(min(count, width)):
                patterns.append(1 << i)

        elif pattern_type == "walking_zeros":
            all_ones = (1 << width) - 1
            for i in range(min(count, width)):
                patterns.append(all_ones ^ (1 << i))

        elif pattern_type == "random":
            for _ in range(count):
                patterns.append(random.getrandbits(width))

        elif pattern_type == "worst_case":
            # Generate CRC worst-case patterns
            patterns.extend([
                0x00000000,
                0xFFFFFFFF,
                0x55555555,
                0xAAAAAAAA,
                0x12345678,
                0x87654321,
                0xFF00FF00,
                0x00FF00FF
            ])
            patterns.extend([random.getrandbits(width) for _ in range(count - 8)])

        elif pattern_type == "boundary":
            for exp in range(width // 8):
                base = 1 << (exp * 8)
                patterns.extend([
                    base - 1,  # Below boundary
                    base,      # At boundary
                    base + 1   # Above boundary
                ])

        return patterns[:count]

    def generate_frame_sequence(self, frame_count: int) -> List[Tuple[int, int, int]]:
        """Generate frame sequence: (count, data, crc)"""
        from .config import TEST_CONFIG

        sequence = []
        sync_byte = TEST_CONFIG["frame_sync_pattern"]
        crc_poly = TEST_CONFIG["crc_polynomial"]

        for count in range(frame_count):
            data = random.getrandbits(32)
            crc = self._calculate_crc8(sync_byte, count, data, crc_poly)
            sequence.append((count, data, crc))

        return sequence

    def _calculate_crc8(self, sync_byte: int, count: int, data: int, poly: int) -> int:
        """Calculate CRC-8 for frame"""
        msg = (sync_byte << 48) | (count << 40) | data
        crc = 0

        for i in range(56):  # 56 bits total
            bit = (msg >> (55 - i)) & 1
            crc_msb = (crc >> 7) & 1
            crc = ((crc << 1) & 0xFF) | bit

            if crc_msb:
                crc ^= poly

        return crc

class ErrorInjector:
    """Inject various types of errors for robustness testing"""

    def __init__(self, error_rate: float = 0.1):
        self.error_rate = error_rate
        self.error_count = 0

    def should_inject_error(self) -> bool:
        """Determine if error should be injected"""
        return random.random() < self.error_rate

    def inject_bit_flip(self, data: int, width: int = 32) -> int:
        """Flip a random bit"""
        if not self.should_inject_error():
            return data

        bit_pos = random.randint(0, width - 1)
        self.error_count += 1
        return data ^ (1 << bit_pos)

    def inject_burst_error(self, data: int, width: int = 32, burst_length: int = 3) -> int:
        """Inject burst error (consecutive bit flips)"""
        if not self.should_inject_error():
            return data

        start_pos = random.randint(0, width - burst_length)
        error_mask = ((1 << burst_length) - 1) << start_pos
        self.error_count += burst_length
        return data ^ error_mask

class TimingAnalyzer:
    """Analyze timing and performance metrics"""

    def __init__(self):
        self.timestamps = []
        self.measurements = {}

    def start_measurement(self, name: str):
        """Start timing measurement"""
        self.timestamps.append((name, cocotb.simulator.get_time()))

    def end_measurement(self, name: str):
        """End timing measurement and record duration"""
        current_time = cocotb.simulator.get_time()

        # Find matching start
        for i, (start_name, start_time) in enumerate(self.timestamps):
            if start_name == name:
                duration = current_time - start_time
                if name not in self.measurements:
                    self.measurements[name] = []
                self.measurements[name].append(duration)
                self.timestamps.pop(i)
                return duration

        logger.warning(f"No start time found for measurement: {name}")
        return None

    def get_statistics(self, name: str) -> Dict[str, float]:
        """Get statistics for a measurement"""
        if name not in self.measurements:
            return {}

        values = self.measurements[name]
        return {
            "count": len(values),
            "min": min(values),
            "max": max(values),
            "avg": sum(values) / len(values),
            "total": sum(values)
        }

class CoverageCollector:
    """Collect functional coverage for test scenarios"""

    def __init__(self):
        self.coverage_points = {}
        self.coverage_hits = {}

    def add_coverage_point(self, name: str, values: List[Any]):
        """Add a coverage point with possible values"""
        self.coverage_points[name] = set(values)
        self.coverage_hits[name] = set()

    def hit_coverage_point(self, name: str, value: Any):
        """Record a hit on a coverage point"""
        if name in self.coverage_points and value in self.coverage_points[name]:
            self.coverage_hits[name].add(value)

    def get_coverage_percentage(self) -> float:
        """Calculate overall coverage percentage"""
        if not self.coverage_points:
            return 0.0

        total_points = sum(len(values) for values in self.coverage_points.values())
        hit_points = sum(len(hits) for hits in self.coverage_hits.values())

        return (hit_points / total_points) * 100 if total_points > 0 else 0.0

    def print_coverage_report(self):
        """Print detailed coverage report"""
        logger.info("=== Coverage Report ===")

        for name, total_values in self.coverage_points.items():
            hit_values = self.coverage_hits[name]
            percentage = (len(hit_values) / len(total_values)) * 100
            missing = total_values - hit_values

            logger.info(f"{name}: {percentage:.1f}% ({len(hit_values)}/{len(total_values)})")

            if missing and len(missing) <= 10:  # Show missing if not too many
                logger.info(f"  Missing: {sorted(missing)}")

class BusMonitor:
    """Monitor and log bus transactions"""

    def __init__(self, name: str, signal_names: List[str]):
        self.name = name
        self.signal_names = signal_names
        self.transactions = []

    async def monitor_transaction(self, dut, valid_signal, ready_signal=None, timeout=1000):
        """Monitor a single bus transaction"""
        start_time = cocotb.simulator.get_time()

        # Wait for valid
        for _ in range(timeout):
            if getattr(dut, valid_signal).value == 1:
                break
            await Timer(1, units="ns")
        else:
            logger.warning(f"{self.name}: Transaction timeout waiting for valid")
            return None

        # Capture transaction data
        transaction = {
            "time": start_time,
            "data": {}
        }

        for signal_name in self.signal_names:
            if hasattr(dut, signal_name):
                transaction["data"][signal_name] = int(getattr(dut, signal_name).value)

        # Wait for ready if provided
        if ready_signal:
            for _ in range(timeout):
                if getattr(dut, ready_signal).value == 1:
                    break
                await Timer(1, units="ns")
            else:
                logger.warning(f"{self.name}: Transaction timeout waiting for ready")
                return None

        self.transactions.append(transaction)
        return transaction

    def get_transaction_count(self) -> int:
        """Get total transaction count"""
        return len(self.transactions)

    def clear_transactions(self):
        """Clear transaction history"""
        self.transactions.clear()

# Helper functions for common operations
async def wait_for_signal(signal, value=1, timeout=1000, units="ns"):
    """Wait for signal to reach specific value"""
    for i in range(timeout):
        if signal.value == value:
            return True
        await Timer(1, units=units)
    return False

async def drive_handshake(dut, valid_signal, ready_signal, data_signal, data, timeout=1000):
    """Drive valid-ready handshake transaction"""
    data_signal.value = data
    getattr(dut, valid_signal).value = 1

    # Wait for ready
    for _ in range(timeout):
        if getattr(dut, ready_signal).value == 1:
            break
        await Timer(1, units="ns")
    else:
        logger.warning("Handshake timeout waiting for ready")
        return False

    getattr(dut, valid_signal).value = 0
    await Timer(1, units="ns")
    return True

def format_binary_value(value, width=None):
    """Format binary value for display"""
    # Handle CocoTB 2.0+ value objects
    if hasattr(value, 'value'):
        value = value.value
    elif hasattr(value, 'integer'):
        value = value.integer

    try:
        if width:
            return f"{int(value):0{width}b}"
        return bin(int(value))
    except (ValueError, TypeError):
        return str(value)

def log_bus_transaction(name, data_dict, timestamp=None):
    """Log bus transaction details"""
    time_str = f"@{timestamp}" if timestamp else ""
    data_str = ", ".join(f"{k}={format_binary_value(v, 32) if 'data' in k else v}"
                        for k, v in data_dict.items())
    logger.info(f"{name} {time_str}: {data_str}")