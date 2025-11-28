#!/usr/bin/env python3
# ============================================================================
# CocoTB Test Framework Validation Script
# ============================================================================

"""
Validation script for the SPI-Coax CocoTB Test Framework

This script validates that all components of the test framework are properly
configured and ready for use. It checks dependencies, file structure,
configuration validity, and basic functionality.
"""

import os
import sys
import importlib.util
import subprocess
import json
from pathlib import Path

class FrameworkValidator:
    def __init__(self):
        self.framework_dir = Path(__file__).parent
        self.project_root = self.framework_dir.parent.parent
        self.results = {
            "passed": 0,
            "failed": 0,
            "warnings": 0,
            "details": []
        }

    def log_result(self, test_name, passed, message, warning=False):
        """Log validation result"""
        status = "PASS" if passed else "FAIL"
        if warning:
            status = "WARN"
            self.results["warnings"] += 1
        elif passed:
            self.results["passed"] += 1
        else:
            self.results["failed"] += 1

        self.results["details"].append({
            "test": test_name,
            "status": status,
            "message": message
        })

        print(f"[{status:4}] {test_name}: {message}")

    def validate_python_environment(self):
        """Validate Python environment and dependencies"""
        print("\n=== Validating Python Environment ===")

        # Check Python version
        if sys.version_info >= (3, 7):
            self.log_result("Python Version", True, f"Python {sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}")
        else:
            self.log_result("Python Version", False, f"Python 3.7+ required, found {sys.version_info}")

        # Check required packages
        required_packages = ["cocotb", "pytest"]
        for package in required_packages:
            try:
                spec = importlib.util.find_spec(package)
                if spec is not None:
                    self.log_result(f"Package: {package}", True, f"Available")
                else:
                    self.log_result(f"Package: {package}", False, f"Not installed")
            except ImportError:
                self.log_result(f"Package: {package}", False, f"Import error")

    def validate_file_structure(self):
        """Validate required file structure"""
        print("\n=== Validating File Structure ===")

        required_files = [
            "config.py",
            "utils.py",
            "__init__.py",
            "test_frame_packer.py",
            "test_manchester_encoder.py",
            "test_cdr.py",
            "test_system_integration.py",
            "test_performance_timing.py",
            "Makefile",
            "README.md"
        ]

        for file_name in required_files:
            file_path = self.framework_dir / file_name
            if file_path.exists():
                self.log_result(f"File: {file_name}", True, f"Found at {file_path}")
            else:
                self.log_result(f"File: {file_name}", False, f"Missing")

    def validate_rtl_sources(self):
        """Validate RTL source files availability"""
        print("\n=== Validating RTL Sources ===")

        rtl_files = [
            "async_fifo_generic.v",
            "frame_packer_100m.v",
            "manchester_encoder_100m.v",
            "cdr_4x_oversampling.v",
            "frame_sync_100m.v",
            "spi_master_rhs2116.v",
            "rhs2116_link_encoder.v",
            "rhs2116_link_decoder.v",
            "top.v"
        ]

        for rtl_file in rtl_files:
            file_path = self.project_root / rtl_file
            if file_path.exists():
                self.log_result(f"RTL: {rtl_file}", True, f"Found at {file_path}")
            else:
                self.log_result(f"RTL: {rtl_file}", False, f"Missing")

    def validate_configuration(self):
        """Validate test configuration"""
        print("\n=== Validating Configuration ===")

        try:
            # Import and validate config
            sys.path.insert(0, str(self.framework_dir))
            import config

            # Check essential configuration
            if hasattr(config, 'TEST_CONFIG'):
                self.log_result("Config: TEST_CONFIG", True, "Available")
            else:
                self.log_result("Config: TEST_CONFIG", False, "Missing")

            if hasattr(config, 'CLOCK_DOMAINS'):
                clock_domains = config.CLOCK_DOMAINS
                expected_domains = ["spi", "sys", "link"]
                if all(domain in clock_domains for domain in expected_domains):
                    self.log_result("Config: CLOCK_DOMAINS", True, f"All required domains present: {expected_domains}")
                else:
                    missing = [d for d in expected_domains if d not in clock_domains]
                    self.log_result("Config: CLOCK_DOMAINS", False, f"Missing domains: {missing}")
            else:
                self.log_result("Config: CLOCK_DOMAINS", False, "Missing")

            # Validate specific configuration values
            test_config = config.TEST_CONFIG
            if test_config.get("target_throughput", 0) > 0:
                self.log_result("Config: Throughput Target", True, f"{test_config['target_throughput']} Mbps")
            else:
                self.log_result("Config: Throughput Target", False, "Invalid value")

            if test_config.get("max_latency_ns", 0) > 0:
                self.log_result("Config: Latency Target", True, f"{test_config['max_latency_ns']} ns")
            else:
                self.log_result("Config: Latency Target", False, "Invalid value")

        except ImportError as e:
            self.log_result("Config Import", False, f"Failed to import config: {e}")
        except Exception as e:
            self.log_result("Config Validation", False, f"Configuration error: {e}")

    def validate_test_modules(self):
        """Validate test module structure"""
        print("\n=== Validating Test Modules ===")

        test_files = [
            "test_frame_packer.py",
            "test_manchester_encoder.py",
            "test_cdr.py",
            "test_system_integration.py",
            "test_performance_timing.py"
        ]

        for test_file in test_files:
            file_path = self.framework_dir / test_file
            if not file_path.exists():
                self.log_result(f"Test: {test_file}", False, "File missing")
                continue

            # Check file contains basic test structure
            try:
                with open(file_path, 'r') as f:
                    content = f.read()

                if "import cocotb" in content:
                    self.log_result(f"Test: {test_file}", True, "CocoTB import found")
                else:
                    self.log_result(f"Test: {test_file}", False, "Missing CocoTB import")

                if "@cocotb.test()" in content:
                    self.log_result(f"Test: {test_file} decorators", True, "Test decorators found")
                else:
                    self.log_result(f"Test: {test_file} decorators", False, "Missing test decorators")

            except Exception as e:
                self.log_result(f"Test: {test_file}", False, f"Error reading file: {e}")

    def validate_simulator_availability(self):
        """Validate Verilog simulator availability"""
        print("\n=== Validating Simulator Availability ===")

        simulators = [
            ("Icarus Verilog", "iverilog", "iverilog -v"),
            ("Verilator", "verilator", "verilator --version"),
            ("ModelSim", "vsim", "vsim -version"),
        ]

        found_any = False
        for name, binary, version_cmd in simulators:
            try:
                result = subprocess.run(version_cmd.split(),
                                      capture_output=True, text=True, timeout=5)
                if result.returncode == 0:
                    self.log_result(f"Simulator: {name}", True, f"Available - {result.stdout.split()[0]}")
                    found_any = True
                else:
                    self.log_result(f"Simulator: {name}", False, "Not found")
            except (subprocess.TimeoutExpired, FileNotFoundError):
                self.log_result(f"Simulator: {name}", False, "Not found")

        if not found_any:
            self.log_result("Simulator Availability", False, "No simulators found - install at least one")

    def validate_makefile(self):
        """Validate Makefile functionality"""
        print("\n=== Validating Makefile ===")

        makefile_path = self.framework_dir / "Makefile"
        if not makefile_path.exists():
            self.log_result("Makefile", False, "Makefile not found")
            return

        # Check for essential targets
        try:
            with open(makefile_path, 'r') as f:
                makefile_content = f.read()

            essential_targets = ["test", "help", "clean", "setup"]
            for target in essential_targets:
                if f".PHONY: {target}" in makefile_content or f"{target}:" in makefile_content:
                    self.log_result(f"Makefile target: {target}", True, "Found")
                else:
                    self.log_result(f"Makefile target: {target}", False, "Missing")

        except Exception as e:
            self.log_result("Makefile parsing", False, f"Error reading Makefile: {e}")

    def validate_utility_functions(self):
        """Validate utility functions"""
        print("\n=== Validating Utility Functions ===")

        try:
            import utils

            utility_classes = [
                "ClockGenerator",
                "ResetController",
                "TestDataGenerator",
                "ErrorInjector",
                "TimingAnalyzer",
                "CoverageCollector"
            ]

            for class_name in utility_classes:
                if hasattr(utils, class_name):
                    self.log_result(f"Utility: {class_name}", True, "Available")
                else:
                    self.log_result(f"Utility: {class_name}", False, "Missing")

        except ImportError as e:
            self.log_result("Utilities import", False, f"Failed to import utils: {e}")
        except Exception as e:
            self.log_result("Utilities validation", False, f"Utilities error: {e}")

    def run_syntax_check(self):
        """Run basic syntax check on Python files"""
        print("\n=== Running Syntax Checks ===")

        python_files = list(self.framework_dir.glob("*.py"))

        for py_file in python_files:
            if py_file.name == "validate_framework.py":
                continue  # Skip this file

            try:
                with open(py_file, 'r') as f:
                    code = f.read()
                compile(code, str(py_file), 'exec')
                self.log_result(f"Syntax: {py_file.name}", True, "Valid Python syntax")
            except SyntaxError as e:
                self.log_result(f"Syntax: {py_file.name}", False, f"Syntax error: {e}")
            except Exception as e:
                self.log_result(f"Syntax: {py_file.name}", False, f"Error: {e}")

    def generate_report(self):
        """Generate validation report"""
        print("\n" + "="*60)
        print("VALIDATION SUMMARY")
        print("="*60)

        total = self.results["passed"] + self.results["failed"]
        pass_rate = (self.results["passed"] / total * 100) if total > 0 else 0

        print(f"Total Tests: {total}")
        print(f"Passed: {self.results['passed']}")
        print(f"Failed: {self.results['failed']}")
        print(f"Warnings: {self.results['warnings']}")
        print(f"Pass Rate: {pass_rate:.1f}%")

        if self.results["failed"] > 0:
            print("\nFAILED TESTS:")
            for detail in self.results["details"]:
                if detail["status"] == "FAIL":
                    print(f"  - {detail['test']}: {detail['message']}")

        if self.results["warnings"] > 0:
            print("\nWARNINGS:")
            for detail in self.results["details"]:
                if detail["status"] == "WARN":
                    print(f"  - {detail['test']}: {detail['message']}")

        # Save detailed report
        report_file = self.framework_dir / "validation_report.json"
        with open(report_file, 'w') as f:
            json.dump(self.results, f, indent=2)
        print(f"\nDetailed report saved to: {report_file}")

        return self.results["failed"] == 0

    def validate_all(self):
        """Run all validation checks"""
        print("SPI-Coax CocoTB Test Framework Validation")
        print("=" * 50)

        self.validate_python_environment()
        self.validate_file_structure()
        self.validate_rtl_sources()
        self.validate_configuration()
        self.validate_test_modules()
        self.validate_simulator_availability()
        self.validate_makefile()
        self.validate_utility_functions()
        self.run_syntax_check()

        return self.generate_report()

def main():
    """Main validation script"""
    validator = FrameworkValidator()
    success = validator.validate_all()

    if success:
        print("\n✅ Framework validation PASSED - Ready for testing!")
        print("\nNext steps:")
        print("1. Install missing dependencies if any")
        print("2. Run: make setup")
        print("3. Run tests: make test")
        sys.exit(0)
    else:
        print("\n❌ Framework validation FAILED - Fix issues before testing")
        sys.exit(1)

if __name__ == "__main__":
    main()