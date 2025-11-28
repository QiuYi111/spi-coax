#!/usr/bin/env python3
"""
Simple test to verify CocoTB installation and basic functionality
"""

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge
from cocotb.clock import Clock

@cocotb.test()
async def test_basic_cocotb(dut):
    """Basic test to verify CocoTB is working"""

    # Create a simple clock
    clock = Clock(dut.clk_sys, 10, unit="ns") if hasattr(dut, 'clk_sys') else None

    if clock:
        cocotb.start_soon(clock.start())

    # Reset sequence
    if hasattr(dut, 'rst_n'):
        dut.rst_n.value = 0
        await Timer(10, unit="ns")
        dut.rst_n.value = 1
        await Timer(10, unit="ns")

    # Simple test logic
    await Timer(100, unit="ns")

    # If we get here, CocoTB is working
    assert True, "Basic CocoTB test passed"

if __name__ == "__main__":
    # This won't work directly, but keeps the file valid Python
    pass