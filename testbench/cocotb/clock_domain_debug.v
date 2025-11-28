`timescale 1ns/1ps

// Clock Domain Debug
module clock_domain_debug();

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

    // Debug variables
    integer sys_cycles, link_cycles;
    integer last_bit_valid_time;
    reg last_manch_in;

    initial begin
        $display("=== CLOCK DOMAIN DEBUG ===");

        // Initialize
        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        sys_cycles = 0; link_cycles = 0;
        last_bit_valid_time = 0;
        last_manch_in = 0;

        // Reset
        #100; rst_n = 1; #100;

        // Monitor clock relationship
        $display("Clock relationship check:");
        for (integer i = 0; i < 10; i = i + 1) begin
            @(posedge clk_sys);
            sys_cycles = sys_cycles + 1;
            $display("Sys cycle %0d at time %0t", sys_cycles, $time);

            // Check corresponding link cycles
            for (integer j = 0; j < 4; j = j + 1) begin
                @(posedge clk_link);
                link_cycles = link_cycles + 1;
                if (j == 0) begin
                    $display("  Link cycle %0d at time %0t (aligned with sys)", link_cycles, $time);
                end
            end
        end

        $display("\nSending slow Manchester pattern for detailed analysis...");

        // Send a single bit and monitor in detail
        tx_en = 1;
        bit_in = 1;  // Send bit '1'
        bit_valid = 1;

        @(posedge clk_sys);
        while (!bit_ready) @(posedge clk_sys);

        bit_valid = 0;
        last_bit_valid_time = $time;
        $display("Bit accepted at sys time %0t", last_bit_valid_time);

        // Monitor Manchester output for this single bit
        $display("Manchester output for single bit:");
        for (integer k = 0; k < 8; k = k + 1) begin  // Extra cycles
            @(posedge clk_sys);
            #1;
            $display("  Sys time %0t: ddr_p=%b", $time, ddr_p);

            // Monitor transitions
            if (ddr_p !== last_manch_in) begin
                $display("    *** TRANSITION at %0t: %b->%b", $time, last_manch_in, ddr_p);
                last_manch_in = ddr_p;
            end
        end

        tx_en = 0;

        $display("\nMonitoring CDR response to single bit...");

        // Reset CDR monitoring
        for (integer m = 0; m < 200; m = m + 1) begin
            @(posedge clk_link);

            if (bit_valid_rec) begin
                $display("CDR output at %0t: bit=%b, lock=%b, strength=%0d, phase=%0d",
                        $time, bit_out, locked, lock_strength, phase_offset);
            end

            // Check lock status every 20 cycles
            if (m % 20 == 0 && m > 0) begin
                $display("CDR status at %0t: lock=%b, strength=%0d", $time, locked, lock_strength);
            end
        end

        $display("\n=== CLOCK DOMAIN ANALYSIS ===");
        $display("System clock cycles: %0d", sys_cycles);
        $display("Link clock cycles: %0d", link_cycles);
        $display("Clock ratio should be 1:2, actual: %0.2f",
                (real)link_cycles / (real)sys_cycles);

        if (abs((real)link_cycles / (real)sys_cycles - 2.0) < 0.1) begin
            $display("Clock domain relationship: CORRECT");
        end else begin
            $display("Clock domain relationship: INCORRECT");
        end

        #100;
        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("clock_domain_debug.vcd");
        $dumpvars(0, clock_domain_debug);
    end

endmodule