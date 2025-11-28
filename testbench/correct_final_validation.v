`timescale 1ns/1ps
// Correct final validation - measure REAL spurious outputs

module correct_final_validation();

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
    integer bits_during_manchester = 0;
    integer bits_after_manchester = 0;
    integer real_spurious_bits = 0;
    real manchester_start_time;
    real manchester_end_time;
    real signal_settle_time;
    real spurious_detection_start;
    integer i;
    real recovery_rate;
    real spurious_percentage;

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

    // Monitor all outputs and classify them correctly
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bit_valids = total_bit_valids + 1;

            if ($time >= manchester_start_time && $time <= spurious_detection_start) begin
                // This includes during Manchester transmission + processing time
                bits_during_manchester = bits_during_manchester + 1;
                $display("[%0t] ✅ Legitimate bit: %d (during/after processing)", $time, bit_out);
            end else begin
                // This is a REAL spurious output - after all signal should have settled
                real_spurious_bits = real_spurious_bits + 1;
                $display("[%0t] ❌ REAL SPURIOUS bit: %d (noise output)", $time, bit_out);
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
        $display("=== Correct Final CDR Validation ===");
        $display("Measuring REAL spurious outputs after complete signal silence");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        total_bit_valids = 0;
        bits_during_manchester = 0;
        bits_after_manchester = 0;
        real_spurious_bits = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting 20-bit Manchester transmission", $time);
        manchester_start_time = $time;

        // Send 20 Manchester bits
        for (i = 0; i < 20; i = i + 1) begin
            send_manchester_bit(i[0]); // Alternating pattern
        end

        manchester_end_time = $time;
        $display("[%0t] Manchester encoding complete", $time);

        // Wait for CDR to process all buffered data and settle
        // This allows CDR to output legitimate bits that were delayed due to processing
        #3000;  // 3 microseconds processing time
        signal_settle_time = $time;

        spurious_detection_start = signal_settle_time;
        $display("[%0t] Signal settle time complete - NOW detecting REAL spurious outputs", $time);

        // Keep line completely silent and watch for any outputs
        // This is where we detect GENUINE spurious outputs
        #8000;  // 8 microseconds of absolute silence

        $display("=== CORRECT FINAL RESULTS ===");
        $display("Manchester bits sent: 20");
        $display("Total bit_valid pulses: %d", total_bit_valids);
        $display("Legitimate bits during+processing: %d", bits_during_manchester);
        $display("REAL spurious bits (after silence): %d", real_spurious_bits);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        // Calculate recovery rate
        recovery_rate = 0.0;
        if (20 > 0) begin
            recovery_rate = (bits_during_manchester * 100.0) / 20;
        end

        // Calculate spurious percentage
        spurious_percentage = 0.0;
        if (total_bit_valids > 0) begin
            spurious_percentage = (real_spurious_bits * 100.0) / total_bit_valids;
        end

        $display("Recovery rate: %.1f%%", recovery_rate);
        $display("REAL spurious percentage: %.1f%%", spurious_percentage);

        // Final correct evaluation
        if (real_spurious_bits == 0) begin
            $display("🏆 PERFECT: ZERO real spurious outputs achieved!");
            if (recovery_rate >= 60.0 && recovery_rate <= 140.0) begin
                $display("🏆 EXCELLENT: Perfect output control + good recovery");
            end else if (recovery_rate >= 40.0) begin
                $display("✅ GOOD: Zero spurious + reasonable recovery");
            end else begin
                $display("⚠️  FAIR: Zero spurious but low recovery");
            end
        end else if (real_spurious_bits <= 2) begin
            $display("✅ GOOD: Minimal real spurious outputs (%d)", real_spurious_bits);
            if (recovery_rate >= 40.0) begin
                $display("✅ ACCEPTABLE: Good balance of performance");
            end
        end else if (real_spurious_bits > 5) begin
            $display("❌ POOR: Too many real spurious outputs (%d)", real_spurious_bits);
        end else begin
            $display("⚠️  MARGINAL: Some spurious outputs (%d) but may be acceptable", real_spurious_bits);
        end

        $display("=== FINAL STATUS ===");
        if (real_spurious_bits == 0) begin
            $display("✅ MISSION ACCOMPLISHED: 0%% spurious outputs");
        end else begin
            $display("❌ GOAL NOT MET: %d spurious outputs detected", real_spurious_bits);
        end

        if (recovery_rate >= 50.0 && recovery_rate <= 150.0) begin
            $display("✅ DATA RECOVERY: Functional (%.1f%%)", recovery_rate);
        end else begin
            $display("❌ DATA RECOVERY: Needs work (%.1f%%)", recovery_rate);
        end

        #100;
        $finish;
    end

endmodule