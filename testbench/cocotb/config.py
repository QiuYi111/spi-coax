# ============================================================================
# CocoTB Test Framework Configuration
# ============================================================================

import os
import sys

# Test Configuration
TEST_CONFIG = {
    # Clock Configuration
    "clock_period_spi": "15.625ns",    # 64MHz
    "clock_period_sys": "10ns",        # 100MHz
    "clock_period_link": "5ns",        # 200MHz
    "reset_active": False,             # Active low reset
    "timeout_cycles": 10000,

    # Test Data Configuration
    "frame_sync_pattern": 0xAA,
    "crc_polynomial": 0x07,
    "spi_data_width": 32,
    "frame_width": 56,

    # Performance Targets
    "target_throughput": 22.85,        # Mbps
    "symbol_rate": 100,                # MHz
    "line_rate": 50,                   # Mbps
    "max_latency_ns": 1000,            # 1 microsecond

    # Test Configuration
    "coverage_enabled": True,
    "waveform_enabled": True,
    "random_seed": 42,
    "max_error_injection": 0.1,        # 10% error rate

    # Test Generation
    "test_vectors_count": 1000,
    "stress_test_duration": "1ms",
    "performance_samples": 10000,

    # Simulation Configuration
    "sim_tool": "icarus",
    "compile_args": ["-g2012"],
    "sim_args": ["-fst"],
}

# Clock Domain Mapping
CLOCK_DOMAINS = {
    "spi": {"name": "clk_spi", "period_ns": 15.625, "freq_mhz": 64},
    "sys": {"name": "clk_sys", "period_ns": 10.0, "freq_mhz": 100},
    "link": {"name": "clk_link", "period_ns": 5.0, "freq_mhz": 200},
}

# Module Test Configuration
MODULE_TESTS = {
    "frame_packer_100m": {
        "clock_domains": ["spi", "sys"],
        "reset_type": "async",
        "critical_paths": ["fifo_to_assembly", "serialization"],
        "test_types": ["functional", "performance", "error_injection"],
    },
    "manchester_encoder_100m": {
        "clock_domains": ["sys"],
        "reset_type": "async",
        "critical_paths": ["ddr_output"],
        "test_types": ["functional", "timing", "ddr_output"],
    },
    "cdr_4x_oversampling": {
        "clock_domains": ["link"],
        "reset_type": "async",
        "critical_paths": ["phase_tracking", "lock_detection"],
        "test_types": ["functional", "lock_time", "jitter_tolerance"],
    },
    "frame_sync_100m": {
        "clock_domains": ["sys"],
        "reset_type": "async",
        "critical_paths": ["correlation_detection"],
        "test_types": ["functional", "acquisition_time", "false_lock"],
    },
    "async_fifo_generic": {
        "clock_domains": ["wr", "rd"],
        "reset_type": "async",
        "critical_paths": ["gray_code", "pointers"],
        "test_types": ["functional", "cdc", "overflow_underflow"],
    },
    "spi_master_rhs2116": {
        "clock_domains": ["spi"],
        "reset_type": "async",
        "critical_paths": ["timing", "command_pipelining"],
        "test_types": ["functional", "timing", "protocol"],
    },
    "rhs2116_link_encoder": {
        "clock_domains": ["spi", "sys"],
        "reset_type": "async",
        "critical_paths": ["spi_to_manchester"],
        "test_types": ["functional", "integration", "performance"],
    },
    "rhs2116_link_decoder": {
        "clock_domains": ["link", "sys"],
        "reset_type": "async",
        "critical_paths": ["manchester_to_parallel"],
        "test_types": ["functional", "integration", "performance"],
    }
}

# Coverage Collection Configuration
COVERAGE_CONFIG = {
    "enabled": True,
    "types": [
        "toggle_coverage",
        "state_coverage",
        "branch_coverage",
        "functional_coverage"
    ],
    "output_format": "xml",
    "merge_files": True,
}

# Random Test Data Generation
RANDOM_CONFIG = {
    "seed": TEST_CONFIG["random_seed"],
    "data_patterns": [
        "alternating",
        "walking_ones",
        "walking_zeros",
        "random",
        "worst_case",
        "boundary"
    ],
    "error_injection_types": [
        "bit_flip",
        "burst_error",
        "clock_jitter",
        "phase_shift",
        "amplitude_noise"
    ]
}

# Test Environment Setup
def get_test_environment():
    """Return formatted environment variables for simulation"""
    env_vars = {}
    for key, value in TEST_CONFIG.items():
        env_vars[f"COCOTB_TEST_{key.upper()}"] = str(value)
    return env_vars

# Test Discovery Configuration
TEST_DISCOVERY = {
    "test_pattern": "test_*.py",
    "exclude_patterns": [
        "utils.py",
        "config.py",
        "drivers.py",
        "*_base.py"
    ],
    "test_order": [
        "unit_tests",
        "integration_tests",
        "performance_tests",
        "stress_tests"
    ]
}