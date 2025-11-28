`timescale 1ns/1ps

// Debug Counters
module debug_counters();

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

    integer bits_sent, bits_received, successful_sends;
    integer i;

    // Debug monitor for sent bits
    always @(posedge clk_sys) begin
        if (rst_n && tx_en && bit_valid && bit_ready) begin
            bits_sent = bits_sent + 1;
            $display("SEND: Time=%0t, Bit=%b, Total=%0d", $time, bit_in, bits_sent);
        end
    end

    // Debug monitor for received bits
    always @(posedge clk_link) begin
        if (rst_n && bit_valid_rec) begin
            bits_received = bits_received + 1;
            $display("RECV: Time=%0t, Bit=%b, Total=%0d, Lock=%b, Strength=%0d",
                    $time, bit_out, bits_received, locked, lock_strength);
        end
    end

    // Monitor ready signals
    always @(posedge clk_sys) begin
        if (rst_n && tx_en) begin
            if (bit_valid && bit_ready) begin
                successful_sends = successful_sends + 1;
            end
        end
    end

    initial begin
        $display("=== DEBUG COUNTERS ===");

        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        bits_sent = 0; bits_received = 0; successful_sends = 0; i = 0;

        #100; rst_n = 1; #100;

        $display("Starting debug transmission...");

        tx_en = 1;

        // Send only 8 bits for clear debugging
        for (i = 0; i < 8; i = i + 1) begin
            bit_in = i[0];  // Alternating 1,0,1,0...
            bit_valid = 1;

            $display("ATTEMPT: Sending bit %0d = %b at time %0t", i, bit_in, $time);

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            $display("SUCCESS: Bit accepted, ready=%b at time %0t", bit_ready, $time);

            bit_valid = 0;

            // Manchester timing
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);
        end

        tx_en = 0;

        $display("Transmission complete. Sent=%0d, Successful=%0d", i, successful_sends);

        // Monitor for CDR output
        for (integer monitor = 0; monitor < 1000; monitor = monitor + 1) begin
            @(posedge clk_link);
        end

        $display("\n=== DEBUG RESULTS ===");
        $display("Loop iterations: %0d", i);
        $display("Bits_sent counter: %0d", bits_sent);
        $display("Successful_sends counter: %0d", successful_sends);
        $display("Bits_received counter: %0d", bits_received);
        $display("Expected: 8 bits sent, some received");

        if (bits_sent == 0 && successful_sends == 8) begin
            $display("PROBLEM: bits_sent counter not working despite successful sends");
        end else if (bits_sent == 8) begin
            $display("GOOD: Counter working correctly");
        end else begin
            $display("UNKNOWN: Unexpected counter behavior");
        end

        #100;
        $finish;
    end

    initial begin
        $dumpfile("debug_counters.vcd");
        $dumpvars(0, debug_counters);
    end

endmodule