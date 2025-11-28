`timescale 1ns/1ps

// Minimal Real Test
module minimal_real_test();

    reg clk_sys, clk_link, rst_n;
    reg tx_en, bit_in, bit_valid;
    wire bit_ready, ddr_p, ddr_n;
    wire manch_in, bit_out, bit_valid_rec, locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    manchester_encoder_100m u_encoder (
        .clk_sys(clk_sys), .rst_n(rst_n), .tx_en(tx_en),
        .bit_in(bit_in), .bit_valid(bit_valid), .bit_ready(bit_ready),
        .ddr_p(ddr_p), .ddr_n(ddr_n)
    );

    assign manch_in = ddr_p;

    cdr_16x_production_ready u_cdr (
        .clk_link(clk_link), .rst_n(rst_n), .manch_in(manch_in),
        .bit_out(bit_out), .bit_valid(bit_valid_rec),
        .locked(locked), .phase_offset(phase_offset),
        .lock_strength(lock_strength)
    );

    initial begin clk_sys = 0; forever #5 clk_sys = ~clk_sys; end
    initial begin clk_link = 0; forever #2.5 clk_link = ~clk_link; end

    integer bits_sent, bits_received;
    integer test_bit;
    real recovery_rate;

    always @(posedge clk_sys) begin
        if (rst_n && tx_en && bit_valid && bit_ready) begin
            bits_sent = bits_sent + 1;
        end
    end

    always @(posedge clk_link) begin
        if (rst_n && bit_valid_rec) begin
            bits_received = bits_received + 1;
        end
    end

    initial begin
        $display("=== MINIMAL REAL TEST ===");

        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        bits_sent = 0; bits_received = 0; test_bit = 0;

        #100; rst_n = 1; #100;

        $display("Test: Send 256 bits, measure what CDR receives");

        tx_en = 1;

        // Send 256 bits of alternating pattern
        for (test_bit = 0; test_bit < 256; test_bit = test_bit + 1) begin
            bit_in = test_bit[0];  // Alternating
            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            bit_valid = 0;

            // Manchester timing
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);
        end

        tx_en = 0;

        $display("32 bits sent. Monitoring CDR...");

        // Monitor CDR for extended time
        for (integer monitor = 0; monitor < 3000; monitor = monitor + 1) begin
            @(posedge clk_link);

            if (bit_valid_rec) begin
                $display("CDR output %0d: bit=%b, lock=%b, strength=%0d",
                        bits_received, bit_out, locked, lock_strength);
            end
        end

        recovery_rate = (bits_sent > 0) ? (bits_received * 100.0) / bits_sent : 0;

        $display("\n=== MINIMAL TEST RESULTS ===");
        $display("Bits sent: %0d", bits_sent);
        $display("Bits received: %0d", bits_received);
        $display("Recovery rate: %0.1f%%", recovery_rate);
        $display("Final lock: %b", locked);
        $display("Final strength: %0d", lock_strength);

        if (recovery_rate >= 50 && bits_received > 0) begin
            $display("RESULT: BASIC FUNCTIONALITY WORKS");
        end else begin
            $display("RESULT: BASIC FUNCTIONALITY FAILS");
        end

        #100;
        $finish;
    end

    initial begin
        $dumpfile("minimal_real_test.vcd");
        $dumpvars(0, minimal_real_test);
    end

endmodule