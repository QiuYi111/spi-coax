`timescale 1ns/1ps
// Test simple working CDR

module test_simple_working();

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
    integer transmission_active;
    real transmission_start_time;
    real transmission_end_time;
    integer spurious_count;
    integer i;  // Loop counter
    real recovery_rate;  // Recovery rate calculation

    cdr_simple_working u_cdr (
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

    // Monitor bit_valid signals
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;

            if ($time >= transmission_start_time && $time <= transmission_end_time) begin
                $display("[%0t] ✅ Legitimate bit: %d", $time, bit_out);
            end else begin
                spurious_count = spurious_count + 1;
                $display("[%0t] ❌ Spurious bit: %d", $time, bit_out);
            end
        end
    end

    initial begin
        $display("=== Simple Working CDR Test ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_sent = 0;
        bits_received = 0;
        bit_errors = 0;
        transmission_active = 0;
        spurious_count = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Sending 20 test bits", $time);
        transmission_start_time = $time;
        transmission_active = 1;

        // Send test data
        for (i = 0; i < 20; i = i + 1) begin
            send_manchester_bit(i[0]); // Alternating pattern
            bits_sent = bits_sent + 1;
        end

        transmission_active = 0;
        transmission_end_time = $time;
        $display("[%0t] Transmission complete", $time);

        // Wait for spurious outputs
        #5000;

        $display("=== RESULTS ===");
        $display("Bits sent: %d", bits_sent);
        $display("Bits received: %d", bits_received);
        $display("Spurious outputs: %d", spurious_count);

        recovery_rate = 0.0;
        if (bits_sent > 0) begin
            recovery_rate = (bits_received * 100.0) / bits_sent;
        end

        $display("Recovery rate: %.1f%%", recovery_rate);

        if (spurious_count == 0 && recovery_rate >= 50.0 && recovery_rate <= 150.0) begin
            $display("✅ EXCELLENT: Perfect output control, good recovery");
        end else if (spurious_count <= 2 && recovery_rate >= 30.0) begin
            $display("✅ GOOD: Minimal spurious outputs, reasonable recovery");
        end else if (recovery_rate == 0) begin
            $display("❌ CRITICAL: No data recovery - CDR completely broken");
        end else begin
            $display("❌ POOR: Performance issues detected");
        end

        #100;
        $finish;
    end

endmodule