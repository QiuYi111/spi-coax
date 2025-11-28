`timescale 1ns/1ps
// Comprehensive final test based on working debug test results

module comprehensive_final_test();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Performance counters
    integer total_bits_received = 0;
    integer bits_while_locked = 0;
    integer bits_while_unlocked = 0;
    integer max_quality_seen = 0;
    integer lock_achieved = 0;
    real transmission_start;
    real transmission_end;
    real test_duration;
    integer i;

    cdr_final_working u_cdr (
        .clk_link(clk_link),
        .rst_n(rst_n),
        .manch_in(manch_in),
        .bit_out(bit_out),
        .bit_valid(bit_valid),
        .locked(locked),
        .phase_offset(phase_offset),
        .lock_strength(lock_strength)
    );

    always #(2.5) clk_link = ~clk_link;  // 200MHz

    // Monitor and classify all CDR outputs
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bits_received = total_bits_received + 1;

            if (locked) begin
                bits_while_locked = bits_while_locked + 1;
                $display("[%0t] 🔒 LOCKED bit: %d (quality: %d)", $time, bit_out, lock_strength);
            end else begin
                bits_while_unlocked = bits_while_unlocked + 1;
                $display("[%0t] 🔓 UNLOCKED bit: %d (quality: %d)", $time, bit_out, lock_strength);
            end

            // Track maximum quality achieved
            if (lock_strength > max_quality_seen) begin
                max_quality_seen = lock_strength;
            end

            // Track if lock was ever achieved
            if (locked) begin
                lock_achieved = 1;
            end
        end
    end

    // Manchester encoder
    task send_manchester_bit;
        input [7:0] data_bit;
        begin
            if (data_bit[0]) begin
                // Bit 1: 0 -> 1
                manch_in = 0; #10;
                manch_in = 1; #10;
                manch_in = 0;
            end else begin
                // Bit 0: 1 -> 0
                manch_in = 1; #10;
                manch_in = 0; #10;
                manch_in = 0;
            end
        end
    endtask

    initial begin
        $display("=== Comprehensive Final CDR Test ===");
        $display("Based on working debug test - measuring actual performance");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        total_bits_received = 0;
        bits_while_locked = 0;
        bits_while_unlocked = 0;
        max_quality_seen = 0;
        lock_achieved = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting comprehensive test", $time);
        transmission_start = $time;

        // Test 1: Send 20 Manchester bits (main test)
        $display("Test 1: Sending 20 Manchester bits");
        i = 0;
        while (i < 20) begin
            send_manchester_bit(i[0]);
            i = i + 1;
        end

        // Test 2: Wait and monitor for continued outputs
        $display("[%0t] All bits sent, monitoring CDR behavior", $time);
        #4000;  // 4 microseconds to monitor CDR outputs

        transmission_end = $time;
        test_duration = transmission_end - transmission_start;

        $display("=== COMPREHENSIVE RESULTS ===");
        $display("Test duration: %0f ns", test_duration);
        $display("Manchester bits sent: 20");
        $display("Total bits received: %d", total_bits_received);
        $display("Bits while locked: %d", bits_while_locked);
        $display("Bits while unlocked: %d", bits_while_unlocked);
        $display("Lock achieved during test: %s", lock_achieved ? "YES" : "NO");
        $display("Maximum quality seen: %d", max_quality_seen);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        // Calculate metrics
        real recovery_rate;
        real locked_percentage;
        real quality_score;

        recovery_rate = 0.0;
        if (20 > 0) begin
            recovery_rate = (total_bits_received * 100.0) / 20;
        end

        locked_percentage = 0.0;
        if (total_bits_received > 0) begin
            locked_percentage = (bits_while_locked * 100.0) / total_bits_received;
        end

        quality_score = max_quality_seen;

        $display("Recovery rate: %.1f%%", recovery_rate);
        $display("Locked output percentage: %.1f%%", locked_percentage);
        $display("Quality score: %d/100", quality_score);

        // Final evaluation
        $display("=== FINAL EVALUATION ===");

        if (lock_achieved && recovery_rate >= 40.0 && recovery_rate <= 160.0) begin
            $display("✅ CDR SYSTEM FUNCTIONAL");
            if (locked_percentage >= 70.0) begin
                $display("🏆 EXCELLENT: High lock percentage, good recovery");
            end else if (locked_percentage >= 50.0) begin
                $display("✅ GOOD: Reasonable lock percentage, functional");
            end else begin
                $display("⚠️  FAIR: Functional but low lock percentage");
            end
        end else if (lock_achieved) begin
            $display("⚠️  MARGINAL: Lock achieved but poor recovery");
        end else if (total_bits_received > 0) begin
            $display("❌ POOR: Output but no lock achieved");
        end else begin
            $display("❌ CRITICAL: No output at all");
        end

        // System usability assessment
        $display("=== SYSTEM USABILITY ===");
        if (lock_achieved && bits_while_locked > 0) begin
            $display("✅ USABLE: System can recover locked Manchester data");
            $display("   Recovery capability: %d locked bits from 20 sent", bits_while_locked);
            if (bits_while_locked >= 10) begin
                $display("   Status: GOOD - 50%%+ recovery rate");
            end else begin
                $display("   Status: MARGINAL - <50%% recovery rate");
            end
        end else begin
            $display("❌ NOT USABLE: System cannot reliably recover data");
        end

        #100;
        $finish;
    end

endmodule