`timescale 1ns/1ps
module tb_simple_cdr_test;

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

    always #2.5 clk_link = ~clk_link;

    initial begin
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_sent = 0;
        bits_received = 0;

        #100;
        rst_n = 1;
        #100;

        // Send simple test pattern
        for (integer i = 0; i < 100; i = i + 1) begin
            // Send Manchester bit
            manch_in = 0;
            #10;
            manch_in = 1;
            #10;
            manch_in = 0;
            bits_sent = bits_sent + 1;
            #20;
        end

        #1000;
        $display("Simple test: Sent %d bits", bits_sent);
        $finish;
    end

    always @(posedge clk_link) begin
        if (bit_valid) begin
            bits_received = bits_received + 1;
            $display("Received bit %d at time %t", bits_received, $time);
        end
    end

endmodule