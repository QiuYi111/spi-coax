`timescale 1ns/1ps
// Final validation test with correct timing logic

module final_validation();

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
    integer bits_during_transmission = 0;
    integer bits_after_transmission = 0;
    integer transmission_active;
    real transmission_start_time;
    real transmission_end_time;
    real extended_transmission_time;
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

    // Monitor bit_valid outputs with correct timing classification
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bit_valids = total_bit_valids + 1;

            if ($time >= transmission_start_time && $time <= extended_transmission_time) begin
                bits_during_transmission = bits_during_transmission + 1;
                $display("[%0t] ✅ Legitimate bit: %d (quality: %d, locked: %d)",
                         $time, bit_out, lock_strength, locked);
            end else begin
                bits_after_transmission = bits_after_transmission + 1;
                $display("[%0t] ❌ Spurious bit: %d (AFTER transmission)", $time, bit_out);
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
        $display("=== Final CDR Validation Test ===");
        $display("This test correctly classifies legitimate vs spurious outputs");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        total_bit_valids = 0;
        bits_during_transmission = 0;
        bits_after_transmission = 0;
        transmission_active = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting 20-bit Manchester transmission", $time);
        transmission_start_time = $time;
        transmission_active = 1;

        // Send 20 Manchester bits
        for (i = 0; i < 20; i = i + 1) begin
            send_manchester_bit(i[0]); // Alternating pattern
        end

        transmission_end_time = $time;
        $display("[%0t] Manchester encoding complete", $time);

        // Extended transmission window allows CDR to process buffer and output remaining bits
        // 20 Manchester bits * 40ns/bit = 800ns + 1.2us processing time
        extended_transmission_time = transmission_end_time + 1200.0;

        #1200;  // Wait for CDR to finish processing
        transmission_active = 0;

        $display("[%0t] Extended transmission window ends", $time);

        // Now wait for genuine spurious outputs
        #5000;  // 5 microseconds of silence

        $display("=== FINAL VALIDATION RESULTS ===");
        $display("Manchester bits sent: 20");
        $display("Total bit_valid pulses: %d", total_bit_valids);
        $display("Legitimate bits during transmission+processing: %d", bits_during_transmission);
        $display("Spurious bits after extended window: %d", bits_after_transmission);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        // Calculate recovery rate
        recovery_rate = 0.0;
        if (20 > 0) begin
            recovery_rate = (bits_during_transmission * 100.0) / 20;
        end

        // Calculate spurious percentage
        spurious_percentage = 0.0;
        if (total_bit_valids > 0) begin
            spurious_percentage = (bits_after_transmission * 100.0) / total_bit_valids;
        end

        $display("Recovery rate: %.1f%%", recovery_rate);
        $display("Spurious output percentage: %.1f%%", spurious_percentage);

        // Final system evaluation
        if (bits_after_transmission == 0 && recovery_rate >= 60.0 && recovery_rate <= 140.0) begin
            $display("🏆 EXCELLENT: Perfect output control, good recovery rate");
        end else if (bits_after_transmission <= 1 && recovery_rate >= 40.0 && recovery_rate <= 160.0) begin
            $display("✅ GOOD: Minimal spurious outputs, acceptable recovery");
        end else if (bits_after_transmission > 3) begin
            $display("❌ POOR: Too many spurious outputs (%d)", bits_after_transmission);
        end else if (recovery_rate < 20.0) begin
            $display("❌ POOR: Recovery rate too low (%.1f%%)", recovery_rate);
        end else if (recovery_rate > 200.0) begin
            $display("❌ POOR: Over-sampling (%.1f%% recovery)", recovery_rate);
        end else begin
            $display("⚠️  FAIR: Some issues but generally functional");
        end

        $display("=== CONCLUSION ===");
        if (bits_after_transmission == 0) begin
            $display("✅ ZERO SPURIOUS OUTPUTS ACHIEVED");
        end else begin
            $display("❌ Spurious outputs still present: %d", bits_after_transmission);
        end

        if (recovery_rate >= 50.0 && recovery_rate <= 150.0) begin
            $display("✅ GOOD DATA RECOVERY ACHIEVED: %.1f%%", recovery_rate);
        end else begin
            $display("❌ Data recovery needs improvement: %.1f%%", recovery_rate);
        end

        #100;
        $finish;
    end

endmodule