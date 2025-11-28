# CocoTB Test Framework for SPI-Coax Project

This directory contains a comprehensive CocoTB-based test framework for the SPI-Coax FPGA project, providing modern Python-based verification for all system modules.

## 🚀 Quick Start

### Prerequisites

```bash
# Install Python dependencies
pip install cocotb pytest pytest-cov flake8

# Install Verilog simulator (choose one)
# Option 1: Icarus Verilog (recommended for development)
sudo apt-get install iverilog

# Option 2: Verilator (faster simulation)
sudo apt-get install verilator

# Option 3: ModelSim/QuestaSim (commercial)
# Ensure modelsim is in your PATH
```

### Running Tests

```bash
# Setup environment
make setup

# Run all tests
make test

# Run specific module tests
make test-module MODULE=frame_packer
make test-module MODULE=manchester_encoder
make test-module MODULE=cdr

# Run with waveforms
make waves MODULE=frame_packer

# Run with coverage
make test-coverage
```

## 📁 Framework Structure

```
cocotb/
├── config.py                 # Test configuration and parameters
├── utils.py                  # Test utilities and helper functions
├── test_frame_packer.py      # Frame packer module tests
├── test_manchester_encoder.py # Manchester encoder tests
├── test_cdr.py              # Clock Data Recovery tests
├── test_system_integration.py # System-level integration tests
├── test_performance_timing.py # Performance and timing verification
├── Makefile                 # Build and test automation
└── README.md               # This documentation
```

## 🧪 Test Categories

### 1. Unit Tests

Individual module testing with comprehensive coverage:

- **Frame Packer** (`test_frame_packer.py`)
  - Basic functionality verification
  - FIFO overflow protection
  - Frame counter rollover
  - Performance testing
  - Error scenario handling
  - Boundary condition testing

- **Manchester Encoder** (`test_manchester_encoder.py`)
  - Basic encoding rules
  - Timing specifications
  - Back-to-back transmission
  - Enable/disable functionality
  - Stress testing
  - Signal integrity

- **CDR** (`test_cdr.py`)
  - Basic lock acquisition
  - Lock time performance
  - Phase tracking
  - Unlock conditions
  - Jitter tolerance
  - Edge cases

### 2. Integration Tests

System-level verification (`test_system_integration.py`):

- End-to-end data integrity
- Multi-clock domain synchronization
- Error recovery mechanisms
- System performance metrics
- Power-on sequences
- Stress conditions

### 3. Performance Tests

Comprehensive timing and performance analysis (`test_performance_timing.py`):

- Frame packer throughput characterization
- Manchester encoder timing accuracy
- CDR lock time characterization
- System latency analysis
- Jitter tolerance characterization
- Power consumption estimation

## ⚙️ Configuration

### Test Configuration (`config.py`)

Key parameters:
- Clock domains: 64MHz (SPI), 100MHz (System), 200MHz (Link)
- Target throughput: 22.85 Mbps
- Maximum latency: 1μs
- Coverage collection enabled
- Error injection rates

### Clock Domains

```python
CLOCK_DOMAINS = {
    "spi": {"name": "clk_spi", "period_ns": 15.625, "freq_mhz": 64},
    "sys": {"name": "clk_sys", "period_ns": 10.0, "freq_mhz": 100},
    "link": {"name": "clk_link", "period_ns": 5.0, "freq_mhz": 200},
}
```

### Test Data Patterns

The framework supports various test data patterns:
- Alternating patterns
- Walking ones/zeros
- Random data
- Worst-case CRC patterns
- Boundary values

## 📊 Coverage and Metrics

### Coverage Collection

```bash
# Run with coverage
make test-coverage

# Coverage reports generated in:
# - coverage/html/    (HTML report)
# - coverage/coverage.xml  (XML report)
```

### Performance Metrics

- **Throughput**: Data transmission rate (Mbps)
- **Latency**: End-to-end delay (nanoseconds)
- **Jitter**: Timing variation (standard deviation)
- **Lock Time**: CDR acquisition time (clock cycles)
- **Power**: Activity-based power estimation (mW)

### Coverage Points

- Functional coverage of data patterns
- State machine coverage
- Input space coverage
- Error condition coverage
- Timing coverage

## 🛠️ Advanced Features

### Error Injection

The framework includes sophisticated error injection capabilities:

```python
error_injector = ErrorInjector(error_rate=0.1)  # 10% error rate
corrupted_data = error_injector.inject_bit_flip(data, width=32)
```

### Timing Analysis

Detailed timing measurement and analysis:

```python
timing = TimingAnalyzer()
timing.start_measurement("operation")
# ... perform operation ...
timing.end_measurement("operation")
stats = timing.get_statistics("operation")
```

### Bus Monitoring

Transaction monitoring and logging:

```python
monitor = BusMonitor("spi_interface", ["din", "din_valid", "tx_bit_ready"])
transaction = await monitor.monitor_transaction(dut, "din_valid", "tx_bit_ready")
```

## 🐛 Debugging

### Waveform Generation

```bash
# Generate waveforms for specific test
make waves MODULE=frame_packer

# Waveforms saved in waves/ directory
# Use GTKWave or your preferred viewer
gtkwave waves/test_frame_packer.fst
```

### Logging

The framework provides detailed logging:

```python
import logging
logger = logging.getLogger(__name__)

logger.info("Test information")
logger.warning("Test warning")
logger.error("Test error")
```

### Debug Mode

```bash
# Run with verbose output
make test MODULE=frame_packer SIM_ARGS="-DDEBUG"

# Run single test case
cd cocotb && python -m pytest test_frame_packer.py::test_frame_packer_basic_functionality -v -s
```

## 📈 Continuous Integration

### CI Pipeline

```bash
# Complete CI test pipeline
make ci-test

# Includes:
# - Environment setup
# - Test execution with coverage
# - Linting checks
# - Report generation
```

### Regression Testing

```bash
# Run regression suite
make test-regression

# Results in XML format for CI systems
```

## 🔧 Customization

### Adding New Tests

1. Create new test file: `test_new_module.py`
2. Import required utilities
3. Use the standard test structure:

```python
import cocotb
from cocotb.triggers import RisingEdge, Timer
from utils import ClockGenerator, ResetController

@cocotb.test()
async def test_new_functionality(dut):
    # Setup
    clock_gen = ClockGenerator(dut)
    reset_ctrl = ResetController(dut)

    await clock_gen.start_all_clocks()
    await reset_ctrl.assert_reset(10)
    await reset_ctrl.deassert_reset()

    # Test logic
    # ...

    # Assertions
    assert condition, "Test failed"
```

### Configuration Changes

Modify `config.py` to adjust:
- Clock frequencies
- Test parameters
- Performance targets
- Coverage settings

### Makefile Customization

Add new targets in `Makefile` for:
- Custom test suites
- Different simulators
- Special build configurations

## 📚 Reference Documentation

### CocoTB Resources

- [CocoTB Documentation](https://docs.cocotb.org/)
- [CocoTB GitHub](https://github.com/cocotb/cocotb)
- [CocoBT Tutorial](https://docs.cocotb.org/en/latest/tutorial.html)

### SPI-Coax Project

- [Project Documentation](../docs/)
- [RTL Source Code](../)
- [Original Testbenches](../)

## 🐛 Troubleshooting

### Common Issues

1. **CocoTB not found**
   ```bash
   pip install cocotb
   ```

2. **Simulator not found**
   ```bash
   # Install Icarus Verilog
   sudo apt-get install iverilog
   ```

3. **Test timeouts**
   - Increase timeout values in test files
   - Check clock generation
   - Verify reset sequences

4. **Import errors**
   ```bash
   # Set Python path
   export PYTHONPATH=$PWD/cocotb:$PYTHONPATH
   ```

### Getting Help

- Check test logs for detailed error messages
- Use waveforms to debug timing issues
- Enable verbose logging with `-v` flag
- Run single test cases to isolate issues

## 📄 License

This test framework follows the same license as the SPI-Coax project.

---

**Last Updated**: 2025-11-24
**Framework Version**: 1.0.0
**CocoTB Version**: Tested with 1.8.0+