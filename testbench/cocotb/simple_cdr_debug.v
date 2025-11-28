`timescale 1ns/1ps

// Simple CDR Debug
module simple_cdr_debug();

    reg clk_sys, clk_link, rst_n;
    reg tx_en, bit_in, bit_valid;
    wire bit_ready, ddr_p, ddr_n;
    wire manch_in, bit_out, bit_valid_rec, locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Manchester encoder
    manchester_encoder_100m u_encoder (
        .clk_sys(clk_sys), .rst_n(rst_n), .tx_en(tx_en),
        .bit_in(bit_in), .bit_valid(bit_valid), .bit_ready(bit_ready),
        .ddr_p(ddr_p), .ddr_n(ddr_n)
    );

    assign manch_in = ddr_p;

    // CDR
    cdr_16x_production_ready u_cdr (
        .clk_link(clk_link), .rst_n(rst_n), .manch_in(manch_in),
        .bit_out(bit_out), .bit_valid(bit_valid_rec),
        .locked(locked), .phase_offset(phase_offset),
        .lock_strength(lock_strength)
    );

    // Clocks
    initial begin clk_sys = 0; forever #5 clk_sys = ~clk_sys; end  // 100MHz
    initial begin clk_link = 0; forever #2.5 clk_link = ~clk_link; end  // 200MHz

    integer valid_count;

    initial begin
        $display("=== SIMPLE CDR DEBUG ===");

        // Initialize
        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        valid_count = 0;

        // Reset
        #100; rst_n = 1; #100;

        // Send test pattern
        tx_en = 1;

        for (integer i = 0; i < 10; i = i + 1) begin
            bit_in = i[0];  // Alternating
            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            bit_valid = 0;

            // Wait 4 cycles for Manchester
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);
        end

        tx_en = 0;

        $display("Pattern sent, monitoring CDR...");

        // Monitor CDR
        for (integer k = 0; k < 500; k = k + 1) begin
            @(posedge clk_link);

            if (bit_valid_rec) begin
                valid_count = valid_count + 1;
                $display("CDR output %0d: bit=%b, lock=%b, strength=%0d, phase=%0d",
                        valid_count, bit_out, locked, lock_strength, phase_offset);
            end

            if (k % 100 == 0 && k > 0) begin
                $display("Status %0d: lock=%b, strength=%0d", k/100, locked, lock_strength);
            end
        end

        $display("\nResults:");
        $display("CDR valid outputs: %0d", valid_count);
        $display("Final lock: %b", locked);
        $display("Final strength: %0d", lock_strength);

        #100;
        $finish;
    end

    initial begin
        $dumpfile("simple_cdr_debug.vcd");
        $dumpvars(0, simple_cdr_debug);
    end

endmodule