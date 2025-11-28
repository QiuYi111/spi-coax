`timescale 1ns/1ps
// Simple debug test to understand actual CDR behavior

module debug_timing_simple();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    integer bits_received;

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

    // Monitor all bit_valid outputs
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;
            $display("[%0t] Bit %d: valid=%d, data=%d, locked=%d, quality=%d",
                     $time, bits_received, bit_valid, bit_out, locked, lock_strength);
        end
    end

    // Simple Manchester encoder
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
        $display("=== Simple CDR Debug Test ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_received = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Sending 10 Manchester bits", $time);

        // Send just a few bits to see what happens
        for (integer i = 0; i < 10; i = i + 1) begin
            $display("[%0t] Sending bit %d (%d)", $time, i, i[0]);
            send_manchester_bit(i[0]);
        end

        $display("[%0t] All bits sent, waiting for CDR outputs", $time);

        // Wait and watch what CDR outputs
        #2000;

        $display("=== DEBUG RESULTS ===");
        $display("Total bits received: %d", bits_received);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        if (bits_received == 0) begin
            $display("❌ PROBLEM: CDR not outputting anything");
        end else if (bits_received > 0 && locked == 0) begin
            $display("⚠️  WARNING: CDR outputting but not locked");
        end else begin
            $display("✅ CDR working and locked");
        end

        #100;
        $finish;
    end

endmodule