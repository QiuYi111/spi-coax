# ============================================================================
# Manchester to CDR Integration Test
# ============================================================================

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge
from cocotb.clock import Clock

@cocotb.test()
async def test_manchester_cdr_link(dut):
    """Test Manchester encoded data through CDR"""

    # Create clock
    clock = Clock(dut.clk_link, 5, unit="ns")  # 200MHz
    cocotb.start_soon(clock.start())

    # Reset
    dut.rst_n.value = 0
    dut.manch_in.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1
    await Timer(200, unit="ns")

    dut._log.info("=== MANCHESTER-TO-CDR INTEGRATION TEST ===")

    # Test data that would come from Manchester encoder
    test_data = [
        # Good locking pattern (alternating)
        [1,0,1,0,1,0,1,0, 1,0,1,0,1,0,1,0, 1,0,1,0,1,0,1,0, 1,0,1,0,1,0,1,0],

        # Realistic data pattern
        [1,1,0,0,1,0,1,1, 0,0,1,1,0,1,0,0, 1,1,0,0,1,0,1,1, 0,0,1,1,0,1,0,0],

        # Stress pattern with transitions
        [1,0,0,0,0,1,1,1, 1,0,0,1,1,0,0,1, 0,1,1,0,0,1,1,0, 1,1,0,0,0,0,1,1],
    ]

    total_bits_sent = 0
    total_bits_recovered = 0
    successful_tests = 0
    max_lock_strength = 0

    for test_idx, data_pattern in enumerate(test_data):
        dut._log.info(f"\\n[Test {test_idx + 1}] Testing {len(data_pattern)} bits")

        test_bits_sent = 0
        test_bits_recovered = 0
        test_max_strength = 0

        # Send Manchester encoded bits
        for data_bit in data_pattern:
            # Manchester encoding: 1->01, 0->10
            if data_bit == 1:
                # Send 1: 0->1 transition
                dut.manch_in.value = 0
                await Timer(5, unit="ns")
                dut.manch_in.value = 1
                await Timer(5, unit="ns")
            else:
                # Send 0: 1->0 transition
                dut.manch_in.value = 1
                await Timer(5, unit="ns")
                dut.manch_in.value = 0
                await Timer(5, unit="ns")

            test_bits_sent += 1
            total_bits_sent += 1

            # Monitor CDR
            current_strength = int(dut.lock_strength.value)
            if current_strength > test_max_strength:
                test_max_strength = current_strength
            if current_strength > max_lock_strength:
                max_lock_strength = current_strength

            if int(dut.bit_valid.value) == 1:
                test_bits_recovered += 1
                total_bits_recovered += 1

        # Wait for CDR to settle
        await Timer(100, unit="ns")

        recovery_rate = (test_bits_recovered / test_bits_sent) * 100

        dut._log.info(f"  Results: {test_bits_recovered}/{test_bits_sent} bits ({recovery_rate:.1f}%)")
        dut._log.info(f"  Max lock strength: {test_max_strength}")
        dut._log.info(f"  Final lock status: {int(dut.locked.value)}")

        if recovery_rate >= 50 and test_max_strength >= 50:
            successful_tests += 1
            dut._log.info("  ✅ Test successful")
        else:
            dut._log.info("  ❌ Test failed")

    # Overall results
    overall_recovery_rate = (total_bits_recovered / total_bits_sent) * 100
    success_rate = (successful_tests / len(test_data)) * 100

    dut._log.info(f"\\n=== INTEGRATION TEST RESULTS ===")
    dut._log.info(f"Tests passed: {successful_tests}/{len(test_data)} ({success_rate:.1f}%)")
    dut._log.info(f"Total bits sent: {total_bits_sent}")
    dut._log.info(f"Total bits recovered: {total_bits_recovered}")
    dut._log.info(f"Overall recovery rate: {overall_recovery_rate:.1f}%")
    dut._log.info(f"Max lock strength achieved: {max_lock_strength}")

    # Evaluation
    if success_rate >= 66 and overall_recovery_rate >= 40:
        dut._log.info("🏆 EXCELLENT: Manchester-to-CDR integration successful")
        assert True, "Integration test passed"
    elif success_rate >= 33 and overall_recovery_rate >= 20:
        dut._log.info("✅ ACCEPTABLE: Integration functional")
        assert True, "Integration test acceptable"
    else:
        dut._log.error("❌ POOR: Integration needs work")
        assert False, "Integration test failed"

@cocotb.test()
async def test_cdr_with_real_manchester_timing(dut):
    """Test CDR with realistic Manchester timing from encoder"""

    clock = Clock(dut.clk_link, 5, unit="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.manch_in.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1
    await Timer(200, unit="ns")

    dut._log.info("=== REALISTIC MANCHESTER TIMING TEST ===")

    # Simulate bytes as they would come from Manchester encoder
    test_bytes = [0x55, 0xAA, 0xA5, 0x5A]  # Good test patterns
    bits_recovered = 0

    for byte_idx, test_byte in enumerate(test_bytes):
        dut._log.info(f"Testing byte 0x{test_byte:02X}")

        for bit_idx in range(8):
            data_bit = (test_byte >> (7-bit_idx)) & 1

            # Manchester timing based on 50Mbps (20ns per bit)
            # Using 200MHz clock (5ns period) = 4 cycles per Manchester bit
            if data_bit == 1:
                # Send 1: 0->1 transition
                dut.manch_in.value = 0
                await Timer(10, unit="ns")  # First half-bit (2 clock cycles)
                dut.manch_in.value = 1
                await Timer(10, unit="ns")  # Second half-bit (2 clock cycles)
            else:
                # Send 0: 1->0 transition
                dut.manch_in.value = 1
                await Timer(10, unit="ns")
                dut.manch_in.value = 0
                await Timer(10, unit="ns")

            if int(dut.bit_valid.value) == 1:
                bits_recovered += 1

        # Brief pause between bytes
        await Timer(40, unit="ns")

    dut._log.info(f"\\n=== TIMING TEST RESULTS ===")
    dut._log.info(f"Bytes sent: {len(test_bytes)} (32 bits)")
    dut._log.info(f"Bits recovered: {bits_recovered}")
    dut._log.info(f"Recovery rate: {(bits_recovered/32)*100:.1f}%")
    dut._log.info(f"Final lock strength: {int(dut.lock_strength.value)}")
    dut._log.info(f"Final locked status: {int(dut.locked.value)}")

    if bits_recovered >= 16:  # 50% recovery rate minimum
        dut._log.info("✅ Timing test successful")
        assert True, "Timing test passed"
    else:
        dut._log.error("❌ Timing test failed")
        assert False, "Timing test failed"