`timescale 1ns/1ps

// Simple but Real End-to-End Test
module simple_real_test();

    // Clock domains
    reg clk_sys, clk_link, rst_n;
    reg tx_en, bit_in, bit_valid;
    wire bit_ready, ddr_p, ddr_n;
    wire manch_in, bit_out, bit_valid_rec, locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Modules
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

    // Clocks
    initial begin clk_sys = 0; forever #5 clk_sys = ~clk_sys; end  // 100MHz
    initial begin clk_link = 0; forever #2.5 clk_link = ~clk_link; end  // 200MHz

    // Statistics
    integer bits_sent, bits_received, bit_errors;
    real start_time, end_time;
    integer wait_loop;
    real duration_us, recovery_rate, error_rate, data_rate_mbps;

    // Simple circular buffer for sent data
    reg [7:0] sent_buffer [0:255];
    integer send_head, recv_tail;

    // Monitor sent bits
    always @(posedge clk_sys) begin
        if (rst_n && tx_en && bit_valid && bit_ready) begin
            bits_sent = bits_sent + 1;
            sent_buffer[send_head] = bit_in;
            send_head = (send_head + 1) % 256;
        end
    end

    // Monitor received bits and compare
    always @(posedge clk_link) begin
        if (rst_n && bit_valid_rec) begin
            bits_received = bits_received + 1;

            // Compare with sent data
            if (recv_tail != send_head) begin
                if (sent_buffer[recv_tail] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                end
                recv_tail = (recv_tail + 1) % 256;
            end
        end
    end

    initial begin
        $display("=== SIMPLE REAL END-TO-END TEST ===");

        // Initialize
        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        bits_sent = 0; bits_received = 0; bit_errors = 0;
        send_head = 0; recv_tail = 0;

        // Reset
        #100; rst_n = 1; #100;

        start_time = $time;
        $display("Starting continuous transmission...");

        tx_en = 1;

        // Send 256 bits of test data
        for (integer i = 0; i < 256; i = i + 1) begin
            // Create pseudo-random pattern
            bit_in = ((i >> 0) ^ (i >> 2) ^ (i >> 5)) & 1'b1;
            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            bit_valid = 0;

            // Manchester encoding time
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);

            // Status update every 32 bits
            if ((i + 1) % 32 == 0) begin
                $display("Sent %0d bits: CDR lock=%b, strength=%0d", i + 1, locked, lock_strength);
            end
        end

        tx_en = 0;
        $display("Transmission complete, waiting for CDR processing...");

        // Wait for CDR to finish processing
        for (wait_loop = 0; wait_loop < 2000; wait_loop = wait_loop + 1) begin
            @(posedge clk_link);
        end

        end_time = $time;

        // Calculate results

        duration_us = (end_time - start_time) / 1000.0;
        recovery_rate = (bits_sent > 0) ? (bits_received * 100.0) / bits_sent : 0;
        error_rate = (bits_received > 0) ? (bit_errors * 100.0) / bits_received : 0;
        data_rate_mbps = (bits_received / 1000000.0) / (duration_us / 1000000.0);

        $display("\n=== REAL TEST RESULTS ===");
        $display("Test duration: %0.2f microseconds", duration_us);
        $display("Bits sent: %0d", bits_sent);
        $display("Bits received: %0d", bits_received);
        $display("Bit errors: %0d", bit_errors);
        $display("Recovery rate: %0.2f%%", recovery_rate);
        $display("Error rate: %0.3f%%", error_rate);
        $display("Data rate: %0.3f Mbps", data_rate_mbps);
        $display("Theoretical max: 25.0 Mbps");
        $display("Efficiency: %0.1f%%", (data_rate_mbps / 25.0) * 100.0);
        $display("Final CDR lock: %b", locked);
        $display("Final CDR strength: %0d", lock_strength);

        // Evaluation
        if (recovery_rate >= 80 && error_rate <= 5 && data_rate_mbps <= 30) begin
            $display("RESULT: GOOD - System performance acceptable");
        end else if (recovery_rate >= 60) begin
            $display("RESULT: MARGINAL - System needs improvement");
        end else begin
            $display("RESULT: POOR - System has significant issues");
        end

        #100;
        $finish;
    end

    initial begin
        $dumpfile("simple_real_test.vcd");
        $dumpvars(0, simple_real_test);
    end

endmodule