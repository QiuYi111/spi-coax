`timescale 1ns/1ps

// Basic Real End-to-End Test
module basic_real_test();

    // Signals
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

    // Counters
    integer bits_sent, bits_received, bit_errors;
    integer i, j, wait_cycles;

    // Data storage
    reg [7:0] sent_data [0:255];
    integer send_ptr, recv_ptr;

    // Monitor sent bits
    always @(posedge clk_sys) begin
        if (rst_n && tx_en && bit_valid && bit_ready) begin
            bits_sent = bits_sent + 1;
            sent_data[send_ptr] = bit_in;
            send_ptr = (send_ptr + 1) & 255;  // modulo 256
        end
    end

    // Monitor received bits
    always @(posedge clk_link) begin
        if (rst_n && bit_valid_rec) begin
            bits_received = bits_received + 1;

            // Compare with sent data
            if (recv_ptr != send_ptr) begin
                if (sent_data[recv_ptr] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                end
                recv_ptr = (recv_ptr + 1) & 255;
            end
        end
    end

    initial begin
        $display("=== BASIC REAL END-TO-END TEST ===");

        // Initialize
        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        bits_sent = 0; bits_received = 0; bit_errors = 0;
        send_ptr = 0; recv_ptr = 0;
        i = 0; j = 0; wait_cycles = 0;

        // Reset
        #100;
        rst_n = 1;
        #100;

        $display("Starting test...");

        tx_en = 1;

        // Send 128 bits of test pattern
        for (i = 0; i < 128; i = i + 1) begin
            // Use simple pattern: alternating bits with some variation
            if ((i & 3) == 0) begin
                bit_in = 1'b1;
            end else if ((i & 3) == 1) begin
                bit_in = 1'b0;
            end else if ((i & 3) == 2) begin
                bit_in = 1'b1;
            end else begin
                bit_in = (i >> 2) & 1'b1;  // Some variation
            end

            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            bit_valid = 0;

            // Wait for Manchester encoding (3 more cycles)
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);

            // Progress report
            if ((i + 1) % 16 == 0) begin
                $display("Sent %0d bits: lock=%b, strength=%0d, received=%0d",
                        i + 1, locked, lock_strength, bits_received);
            end
        end

        tx_en = 0;

        $display("Transmission complete. Waiting for CDR...");

        // Wait for CDR processing
        for (wait_cycles = 0; wait_cycles < 2000; wait_cycles = wait_cycles + 1) begin
            @(posedge clk_link);
        end

        // Final results
        real recovery_rate, error_rate;

        if (bits_sent > 0) begin
            recovery_rate = (bits_received * 100.0) / bits_sent;
        end else begin
            recovery_rate = 0;
        end

        if (bits_received > 0) begin
            error_rate = (bit_errors * 100.0) / bits_received;
        end else begin
            error_rate = 0;
        end

        $display("\n=== RESULTS ===");
        $display("Bits sent: %0d", bits_sent);
        $display("Bits received: %0d", bits_received);
        $display("Recovery rate: %0.1f%%", recovery_rate);
        $display("Bit errors: %0d", bit_errors);
        $display("Error rate: %0.2f%%", error_rate);
        $display("Final lock: %b", locked);
        $display("Final strength: %0d", lock_strength);

        // Data rate calculation
        real test_duration_us, data_rate_mbps;
        test_duration_us = (128.0 * 40.0) / 1000.0;  // 128 bits * 40ns per bit
        data_rate_mbps = (bits_received / 1000000.0) / (test_duration_us / 1000000.0);

        $display("Estimated data rate: %0.2f Mbps", data_rate_mbps);
        $display("Theoretical maximum: 25.0 Mbps");

        // Evaluation
        if (recovery_rate >= 80 && error_rate <= 5.0 && data_rate_mbps <= 30.0) begin
            $display("RESULT: GOOD - Performance acceptable");
        end else if (recovery_rate >= 60) begin
            $display("RESULT: MARGINAL - Needs improvement");
        else begin
            $display("RESULT: POOR - Has issues");
        end

        #100;
        $finish;
    end

    initial begin
        $dumpfile("basic_real_test.vcd");
        $dumpvars(0, basic_real_test);
    end

endmodule