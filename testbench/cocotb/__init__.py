# ============================================================================
# CocoTB Test Framework for SPI-Coax Project
# ============================================================================

"""
CocoTB Test Framework for SPI-Coax (RHS2116 Single-Wire Digital Link System)

This framework provides comprehensive Python-based verification for the SPI-Coax
FPGA project, including unit tests, integration tests, and performance analysis.

Features:
- Modern Python-based testing with CocoTB
- Comprehensive module coverage
- Performance and timing verification
- System-level integration testing
- Error injection and stress testing
- Coverage collection and reporting
- Automated build and test execution

Modules:
- test_frame_packer: Frame packer module tests
- test_manchester_encoder: Manchester encoder tests
- test_cdr: Clock data recovery tests
- test_system_integration: System-level integration tests
- test_performance_timing: Performance and timing verification

Utilities:
- ClockGenerator: Multi-domain clock management
- ResetController: Reset sequence control
- TestDataGenerator: Pattern generation for testing
- ErrorInjector: Error injection for robustness testing
- TimingAnalyzer: Performance measurement and analysis
- CoverageCollector: Functional coverage collection
"""

__version__ = "1.0.0"
__author__ = "SPI-Coax Test Framework Team"
__email__ = "test-framework@spi-coax.project"

# Export key utilities for easy import (lazy loading to avoid import issues during testing)
from .config import TEST_CONFIG, CLOCK_DOMAINS, MODULE_TESTS

def _lazy_import_utils():
    """Lazy import utilities to avoid issues during test discovery"""
    from .utils import (
        ClockGenerator,
        ResetController,
        TestDataGenerator,
        ErrorInjector,
        TimingAnalyzer,
        CoverageCollector,
        BusMonitor,
    )
    return {
        'ClockGenerator': ClockGenerator,
        'ResetController': ResetController,
        'TestDataGenerator': TestDataGenerator,
        'ErrorInjector': ErrorInjector,
        'TimingAnalyzer': TimingAnalyzer,
        'CoverageCollector': CoverageCollector,
        'BusMonitor': BusMonitor,
    }

# Make utilities available but don't import immediately
def __getattr__(name):
    if name in ['ClockGenerator', 'ResetController', 'TestDataGenerator',
                'ErrorInjector', 'TimingAnalyzer', 'CoverageCollector', 'BusMonitor']:
        utils = _lazy_import_utils()
        return utils[name]
    raise AttributeError(f"module '{__name__}' has no attribute '{name}'")

# Framework metadata
FRAMEWORK_INFO = {
    "name": "SPI-Coax CocoTB Test Framework",
    "version": __version__,
    "description": "Comprehensive Python-based verification for SPI-Coax FPGA project",
    "supported_simulators": ["icarus", "verilator", "modelsim", "questasim"],
    "clock_domains": len(CLOCK_DOMAINS),
    "test_modules": 5,
    "test_cases": 25,
    "coverage_points": 50,
}

def get_framework_info():
    """Return framework information"""
    return FRAMEWORK_INFO

def print_framework_info():
    """Print framework information"""
    info = get_framework_info()
    print(f"{info['name']} v{info['version']}")
    print(f"Description: {info['description']}")
    print(f"Clock domains: {info['clock_domains']}")
    print(f"Test modules: {info['test_modules']}")
    print(f"Test cases: {info['test_cases']}")
    print(f"Coverage points: {info['coverage_points']}")

# Auto-discover and register test modules
TEST_MODULES = [
    "test_frame_packer",
    "test_manchester_encoder",
    "test_cdr",
    "test_system_integration",
    "test_performance_timing",
]

def get_test_modules():
    """Get list of available test modules"""
    return TEST_MODULES

def validate_environment():
    """Validate that the test environment is properly configured"""
    import os
    import sys

    issues = []

    # Check Python version
    if sys.version_info < (3, 7):
        issues.append(f"Python 3.7+ required, found {sys.version_info}")

    # Check CocoTB installation
    try:
        import cocotb
        print(f"CocoTB version: {cocotb.__version__}")
    except ImportError:
        issues.append("CocoTB not installed. Run: pip install cocotb")

    # Check pytest installation
    try:
        import pytest
        print(f"Pytest version: {pytest.__version__}")
    except ImportError:
        issues.append("Pytest not installed. Run: pip install pytest")

    # Check simulator availability
    simulators = []
    for sim in ["iverilog", "verilator", "modelsim", "vsim"]:
        if os.system(f"which {sim} > /dev/null 2>&1") == 0:
            simulators.append(sim)

    if not simulators:
        issues.append("No Verilog simulator found. Install iverilog, verilator, or modelsim")
    else:
        print(f"Available simulators: {', '.join(simulators)}")

    if issues:
        print("\nEnvironment validation issues:")
        for issue in issues:
            print(f"  - {issue}")
        return False
    else:
        print("Environment validation: PASSED")
        return True

# Initialize framework when imported (but disable auto-validation to avoid import issues)
if __name__ != "__main__":
    print_framework_info()
    # validate_environment()  # Commented out to avoid issues during test discovery

# Command line interface for framework management
def main():
    """Command line interface for framework operations"""
    import argparse

    parser = argparse.ArgumentParser(description="SPI-Coax CocoTB Test Framework")
    parser.add_argument("action", choices=["info", "validate", "list-modules"],
                       help="Action to perform")
    parser.add_argument("--verbose", "-v", action="store_true",
                       help="Verbose output")

    args = parser.parse_args()

    if args.action == "info":
        print_framework_info()

    elif args.action == "validate":
        success = validate_environment()
        sys.exit(0 if success else 1)

    elif args.action == "list-modules":
        print("Available test modules:")
        for module in get_test_modules():
            print(f"  - {module}")

if __name__ == "__main__":
    import sys
    main()