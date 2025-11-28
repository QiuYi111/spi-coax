`timescale 1ns/1ps
// Test with proper transmission timing windows

module test_proper_timing();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    integer bits_sent;
    integer bits_received;
    integer bit_errors;
    integer legitimate_bits;
    integer spurious_bits;
    integer i;
    real recovery_rate;
    real legitimate_count;
    real transmission_start_time;
    real transmission_end_time;
    real quiet_period_start;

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

    // Manchester encoder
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

    // Monitor bit_valid signals with proper timing windows
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;

            if ($time >= transmission_start_time && $time <= quiet_period_start) begin
                legitimate_bits = legitimate_bits + 1;
                $display("[%0t] ✅ Legitimate bit: %d (CDR working)", $time, bit_out);
            end else begin
                spurious_bits = spurious_bits + 1;
                $display("[%0t] ❌ Spurious bit: %d (AFTER quiet period)", $time, bit_out);
            end
        end
    end

    initial begin
        $display("=== Test with Proper Transmission Timing ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_sent = 0;
        bits_received = 0;
        bit_errors = 0;
        legitimate_bits = 0;
        spurious_bits = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting 20-bit Manchester transmission", $time);
        transmission_start_time = $time;

        // Send test data
        for (i = 0; i < 20; i = i + 1) begin
            send_manchester_bit(i[0]); // Alternating pattern: 1,0,1,0...
            bits_sent = bits_sent + 1;
        end

        transmission_end_time = $time;
        $display("[%0t] Manchester encoding complete", $time);
        $display("Transmission duration: %0f ns", transmission_end_time - transmission_start_time);

        // Allow CDR to process remaining bits + buffer clearance
        #1000;  // 1 microsecond processing window

        quiet_period_start = $time;
        $display("[%0t] Quiet period starts - legitimate outputs should stop", $time);

        // Wait much longer to detect actual spurious outputs
        #5000;

        $display("=== ACCURATE RESULTS ===");
        $display("Bits sent (Manchester): %d", bits_sent);
        $display("Bits received (CDR): %d", bits_received);
        $display("Legitimate bits during transmission+processing: %d", legitimate_bits);
        $display("Spurious bits after quiet period: %d", spurious_bits);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        recovery_rate = 0.0;
        if (bits_sent > 0) begin
            recovery_rate = (legitimate_bits * 100.0) / bits_sent;
        end

        $display("Legitimate recovery rate: %.1f%%", recovery_rate);

        // Final evaluation
        if (spurious_bits == 0 && recovery_rate >= 50.0 && recovery_rate <= 150.0) begin
            $display("🏆 EXCELLENT: Zero spurious outputs, good recovery");
        end else if (spurious_bits <= 2 && recovery_rate >= 40.0 && recovery_rate <= 120.0) begin
            $display("✅ GOOD: Minimal spurious outputs, acceptable recovery");
        end else if (spurious_bits > 2) begin
            $display("❌ POOR: Too many spurious outputs (%d)", spurious_bits);
        end else if (recovery_rate == 0) begin
            $display("❌ CRITICAL: CDR not recovering any data");
        end else begin
            $display("❌ POOR: Multiple issues (Spurious: %d, Recovery: %.1f%%)", spurious_bits, recovery_rate);
        end

        #100;
        $finish;
    end

endmodule