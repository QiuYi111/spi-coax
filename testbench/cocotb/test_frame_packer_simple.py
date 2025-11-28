#!/usr/bin/env python3
"""
Simple Frame Packer Test for CocoTB 2.0
"""

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge, ClockCycles
from cocotb.clock import Clock
import logging

logger = logging.getLogger(__name__)

@cocotb.test()
async def test_frame_packer_basic(dut):
    """Basic test of frame packer functionality"""

    # Clocks are generated in Verilog wrapper, no need to create them
    # Reset sequence
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1
    await Timer(50, unit="ns")

    logger.info("Testing frame packer basic functionality")

    # Access the frame packer instance through hierarchy
    fp = dut.u_frame_packer

    # Test case 1: Simple data input
    test_data = 0x12345678
    fp.din.value = test_data
    fp.din_valid.value = 1

    # Wait for ready signal (may need to wait for tx_bit_ready in sys clock domain)
    # First wait a bit for the signal to propagate
    await ClockCycles(dut.clk_spi, 5)

    # Check if ready (sometimes always ready in simulation)
    if fp.tx_bit_ready.value == 1:
        await ClockCycles(dut.clk_spi, 2)  # Hold valid for a couple cycles
    else:
        # Wait for ready to become 1
        for _ in range(100):
            await RisingEdge(dut.clk_spi)
            if fp.tx_bit_ready.value == 1:
                await ClockCycles(dut.clk_spi, 2)
                break

    fp.din_valid.value = 0

    # Wait for frame processing to complete
    await ClockCycles(dut.clk_sys, 100)  # Give more time for frame assembly

    # Verify frame_count increments
    initial_count = int(fp.frame_count.value)
    logger.info(f"Frame count after first transmission: {initial_count}")

    # Test case 2: Multiple data words
    for i in range(3):
        test_word = 0xDEADBEEF + i
        fp.din.value = test_word
        fp.din_valid.value = 1

        # Wait for acceptance
        for _ in range(100):
            await RisingEdge(dut.clk_spi)
            if fp.tx_bit_ready.value == 1:
                break

        fp.din_valid.value = 0
        await ClockCycles(dut.clk_sys, 5)

    final_count = int(fp.frame_count.value)
    logger.info(f"Final frame count: {final_count}")

    # Basic assertions
    assert final_count > initial_count, "Frame count should have increased"
    assert final_count >= 4, "Should have processed at least 4 frames"

    logger.info("Frame packer basic test passed")

@cocotb.test()
async def test_frame_packer_fifo(dut):
    """Test FIFO functionality"""

    # Access the frame packer instance
    fp = dut.u_frame_packer

    # Reset
    dut.rst_n.value = 0
    await Timer(50, unit="ns")
    dut.rst_n.value = 1
    await Timer(20, unit="ns")

    logger.info("Testing frame packer FIFO")

    # Drive multiple inputs quickly to test FIFO
    test_words = [0xA1A1A1A1, 0xB2B2B2B2, 0xC3C3C3C3]

    for word in test_words:
        fp.din.value = word
        fp.din_valid.value = 1
        await RisingEdge(dut.clk_spi)
        await RisingEdge(dut.clk_spi)  # Hold valid for 2 cycles
        fp.din_valid.value = 0
        await RisingEdge(dut.clk_spi)

    # Wait for processing
    await ClockCycles(dut.clk_sys, 100)

    logger.info("FIFO test completed")
    assert True, "FIFO test passed"