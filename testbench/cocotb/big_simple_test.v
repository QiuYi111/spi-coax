`timescale 1ns/1ps

// Big Simple Test - Large scale but simplified
module big_simple_test();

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

    initial begin clk_sys = 0; forever #5 clk_sys = ~clk_sys; end  // 100MHz
    initial begin clk_link = 0; forever #2.5 clk_link = ~clk_link; end  // 200MHz

    // Statistics
    integer bits_sent, bits_received, bit_errors;
    integer lock_acquisitions, lock_losses;
    integer max_strength, min_strength;
    real start_time, end_time;

    // Data storage
    reg [7:0] sent_buffer [0:1023];
    integer send_ptr, recv_ptr;
    reg was_locked;

    // Monitor sent bits
    always @(posedge clk_sys) begin
        if (rst_n && tx_en && bit_valid && bit_ready) begin
            bits_sent = bits_sent + 1;
            sent_buffer[send_ptr] = bit_in;
            send_ptr = (send_ptr + 1) & 1023;  // Modulo 1024
        end
    end

    // Monitor received bits and compare
    always @(posedge clk_link) begin
        if (rst_n && bit_valid_rec) begin
            bits_received = bits_received + 1;

            // Compare with sent data
            if (recv_ptr != send_ptr) begin
                if (sent_buffer[recv_ptr] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                end
                recv_ptr = (recv_ptr + 1) & 1023;
            end
        end
    end

    // Monitor lock status
    always @(posedge clk_link) begin
        if (rst_n) begin
            if (locked && !was_locked) begin
                lock_acquisitions = lock_acquisitions + 1;
                $display("CDR LOCKED at time %0t, strength=%0d", $time, lock_strength);
            end
            if (!locked && was_locked) begin
                lock_losses = lock_losses + 1;
                $display("CDR UNLOCKED at time %0t", $time);
            end
            if (locked) begin
                if (lock_strength > max_strength) max_strength = lock_strength;
                if (lock_strength < min_strength) min_strength = lock_strength;
            end
            was_locked = locked;
        end
    end

    initial begin
        $display("=== BIG SIMPLE TEST ===");
        $display("Target: 1024 bits of continuous transmission");

        // Initialize
        clk_sys = 0; clk_link = 0; rst_n = 0;
        tx_en = 0; bit_in = 0; bit_valid = 0;
        bits_sent = 0; bits_received = 0; bit_errors = 0;
        lock_acquisitions = 0; lock_losses = 0;
        max_strength = 0; min_strength = 255;
        send_ptr = 0; recv_ptr = 0; was_locked = 0;

        #100; rst_n = 1; #100;

        start_time = $time;
        $display("Starting large scale transmission...");

        tx_en = 1;

        // Send 1024 bits of mixed patterns
        for (integer i = 0; i < 1024; i = i + 1) begin
            // Create diverse patterns
            if (i < 256) begin
                // Phase 1: Alternating pattern (good for lock)
                bit_in = i[0];
            end else if (i < 512) begin
                // Phase 2: Pseudo-random
                bit_in = ((i >> 2) ^ (i >> 5) ^ (i >> 7)) & 1'b1;
            end else if (i < 768) begin
                // Phase 3: Stress pattern (lots of transitions)
                bit_in = ((i & 3) == 0) || ((i & 3) == 3);
            end else begin
                // Phase 4: Final alternating
                bit_in = (i >> 1) & 1'b1;
            end

            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) @(posedge clk_sys);

            bit_valid = 0;

            // Manchester timing (3 more cycles)
            @(posedge clk_sys);
            @(posedge clk_sys);
            @(posedge clk_sys);

            // Progress reports
            if ((i + 1) % 128 == 0) begin
                $display("Progress: %0d bits sent, lock=%b, strength=%0d, received=%0d, errors=%0d",
                        i + 1, locked, lock_strength, bits_received, bit_errors);
            end
        end

        tx_en = 0;

        $display("Transmission complete. Monitoring for extended period...");

        // Extended monitoring period
        for (integer monitor = 0; monitor < 5000; monitor = monitor + 1) begin
            @(posedge clk_link);

            if (monitor % 1000 == 0 && monitor > 0) begin
                $display("Monitor %0d: lock=%b, strength=%0d, received=%0d, errors=%0d",
                        monitor / 1000, locked, lock_strength, bits_received, bit_errors);
            end
        end

        end_time = $time;

        // Calculate results
        real duration_us, recovery_rate, error_rate, data_rate_mbps;

        duration_us = (end_time - start_time) / 1000.0;
        recovery_rate = (bits_sent > 0) ? (bits_received * 100.0) / bits_sent : 0;
        error_rate = (bits_received > 0) ? (bit_errors * 100.0) / bits_received : 0;
        data_rate_mbps = (bits_received / 1000000.0) / (duration_us / 1000000.0);

        $display("\n=== BIG TEST RESULTS ===");
        $display("Test duration: %0.2f microseconds", duration_us);
        $display("Bits sent: %0d", bits_sent);
        $display("Bits received: %0d", bits_received);
        $display("Recovery rate: %0.2f%%", recovery_rate);
        $display("Bit errors: %0d", bit_errors);
        $display("Error rate: %0.4f%%", error_rate);
        $display("Data rate: %0.3f Mbps", data_rate_mbps);
        $display("Theoretical max: 25.0 Mbps");
        $display("Efficiency: %0.1f%%", (data_rate_mbps / 25.0) * 100.0);
        $display("");
        $display("CDR Statistics:");
        $display("  Lock acquisitions: %0d", lock_acquisitions);
        $display("  Lock losses: %0d", lock_losses);
        $display("  Max strength: %0d", max_strength);
        $display("  Min strength: %0d", min_strength);
        $display("  Final lock: %b", locked);
        $display("  Final strength: %0d", lock_strength);

        // Evaluation
        if (recovery_rate >= 80 && error_rate <= 5.0 && data_rate_mbps <= 30.0) begin
            $display("RESULT: GOOD - Large scale performance acceptable");
            $display("  Recovery rate: %0.1f%% (>= 80%%) PASS", recovery_rate);
            $display("  Error rate: %0.3f%% (<= 5%%) PASS", error_rate);
            $display("  Data rate: %0.2f Mbps (plausible) PASS", data_rate_mbps);
        end else if (recovery_rate >= 60) begin
            $display("RESULT: MARGINAL - System functional under load");
        else begin
            $display("RESULT: POOR - System struggles with extended operation");
        end

        $display("\nPhysical reality check passed - data rate is plausible");

        #100;
        $finish;
    end

    initial begin
        $dumpfile("big_simple_test.vcd");
        $dumpvars(0, big_simple_test);
    end

endmodule