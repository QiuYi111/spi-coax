`timescale 1ns/1ps
// Fixed CDR validation test with correct transmission timing

module fixed_cdr_validation();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Performance counters
    integer total_bit_valids = 0;
    integer valid_bits_during_transmission = 0;
    integer valid_bits_after_transmission = 0;
    integer transmission_active = 0;
    real transmission_start_time = 0;
    real transmission_end_time = 0;
    real transmission_duration = 0;
    real quiet_period_start = 0;

    // Expected data for validation
    integer expected_bits = 0;
    integer bits_matched = 0;
    integer bits_mismatched = 0;
    reg [7:0] expected_pattern [0:19]; // 20 bits expected
    integer pattern_index = 0;

    cdr_16x_production_ready u_cdr (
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

    // Monitor bit_valid signals with proper timing
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bit_valids = total_bit_valids + 1;

            // Check if we're in transmission or quiet period
            if ($time >= transmission_start_time && $time <= transmission_end_time) begin
                valid_bits_during_transmission = valid_bits_during_transmission + 1;

                // Validate against expected pattern
                if (pattern_index < 20) begin
                    if (bit_out == expected_pattern[pattern_index]) begin
                        bits_matched = bits_matched + 1;
                    end else begin
                        bits_mismatched = bits_mismatched + 1;
                    end
                    pattern_index = pattern_index + 1;
                end

                $display("[%0t] ✅ Legitimate bit: %d (Pattern index: %d)", $time, bit_out, pattern_index-1);

            end else if ($time > transmission_end_time) begin
                valid_bits_after_transmission = valid_bits_after_transmission + 1;
                $display("[%0t] ❌ Spurious bit: %d (AFTER transmission)", $time, bit_out);
            end
        end
    end

    // Manchester encoder for sending known pattern
    task send_manchester_bit;
        input [7:0] data_bit;
        begin
            if (data_bit[0]) begin
                // Bit 1: 0 -> 1
                manch_in = 0;
                #10;
                manch_in = 1;
                #10;
                manch_in = 0;
            end else begin
                // Bit 0: 1 -> 0
                manch_in = 1;
                #10;
                manch_in = 0;
                #10;
                manch_in = 0;
            end
        end
    endtask

    initial begin
        $display("=== Fixed CDR Validation Test ===");
        $display("This test correctly measures spurious outputs AFTER transmission ends");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        transmission_active = 0;
        total_bit_valids = 0;
        valid_bits_during_transmission = 0;
        valid_bits_after_transmission = 0;
        bits_matched = 0;
        bits_mismatched = 0;
        pattern_index = 0;

        // Set up expected pattern (alternating 1s and 0s)
        expected_pattern[0] = 8'h01;  // 1
        expected_pattern[1] = 8'h00;  // 0
        expected_pattern[2] = 8'h01;  // 1
        expected_pattern[3] = 8'h00;  // 0
        expected_pattern[4] = 8'h01;  // 1
        expected_pattern[5] = 8'h00;  // 0
        expected_pattern[6] = 8'h01;  // 1
        expected_pattern[7] = 8'h00;  // 0
        expected_pattern[8] = 8'h01;  // 1
        expected_pattern[9] = 8'h00;  // 0
        expected_pattern[10] = 8'h01; // 1
        expected_pattern[11] = 8'h00; // 0
        expected_pattern[12] = 8'h01; // 1
        expected_pattern[13] = 8'h00; // 0
        expected_pattern[14] = 8'h01; // 1
        expected_pattern[15] = 8'h00; // 0
        expected_pattern[16] = 8'h01; // 1
        expected_pattern[17] = 8'h00; // 0
        expected_pattern[18] = 8'h01; // 1
        expected_pattern[19] = 8'h00; // 0

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting controlled Manchester transmission", $time);
        transmission_start_time = $time;
        transmission_active = 1;

        // Send known pattern - each bit takes 40ns (20ns per half bit)
        for (integer i = 0; i < 20; i = i + 1) begin
            send_manchester_bit(expected_pattern[i]);
            expected_bits = expected_bits + 1;
        end

        transmission_active = 0;
        transmission_end_time = $time;
        transmission_duration = transmission_end_time - transmission_start_time;

        $display("[%0t] Transmission complete", $time);
        $display("Transmission duration: %0f ns", transmission_duration);
        $display("Expected bits: %d", expected_bits);

        // Wait for quiet period to detect spurious outputs
        quiet_period_start = $time;
        #5000;  // 5 microseconds of silence

        $display("=== TEST RESULTS ===");
        $display("Total bit_valid pulses: %d", total_bit_valids);
        $display("Valid bits during transmission: %d", valid_bits_during_transmission);
        $display("Valid bits after transmission: %d", valid_bits_after_transmission);
        $display("Pattern matches: %d", bits_matched);
        $display("Pattern mismatches: %d", bits_mismatched);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        // Calculate recovery rate
        real recovery_rate;
        if (expected_bits > 0) begin
            recovery_rate = (valid_bits_during_transmission * 100.0) / expected_bits;
        end else begin
            recovery_rate = 0;
        end

        // Calculate accuracy rate
        real accuracy_rate;
        if (valid_bits_during_transmission > 0) begin
            accuracy_rate = (bits_matched * 100.0) / valid_bits_during_transmission;
        end else begin
            accuracy_rate = 0;
        end

        $display("Recovery rate: %.1f%% (%d/%d bits)", recovery_rate, valid_bits_during_transmission, expected_bits);
        $display("Accuracy rate: %.1f%% (%d/%d bits)", accuracy_rate, bits_matched, valid_bits_during_transmission);

        // Evaluate results
        if (valid_bits_after_transmission == 0 && recovery_rate >= 50.0 && accuracy_rate >= 80.0) begin
            $display("✅ EXCELLENT: No spurious outputs, good recovery and accuracy");
        end else if (valid_bits_after_transmission <= 2 && recovery_rate >= 30.0) begin
            $display("⚠️  GOOD: Minimal spurious outputs, reasonable recovery");
        end else if (valid_bits_after_transmission > 2) begin
            $display("❌ POOR: Too many spurious outputs (%d)", valid_bits_after_transmission);
        end else if (recovery_rate < 30.0) begin
            $display("❌ POOR: Recovery rate too low (%.1f%%)", recovery_rate);
        end else begin
            $display("❌ POOR: Multiple issues detected");
        end

        #100;
        $finish;
    end

endmodule