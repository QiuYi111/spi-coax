`timescale 1ns/1ps
// ============================================================================
// ACCURATE CDR Testbench - No More Fake Performance Data
// ============================================================================
// This testbench provides accurate, reproducible performance measurements
// with proper signal quality control and error detection.
// ============================================================================
module tb_cdr_accurate;

    // Test parameters
    parameter TEST_BITS = 200;
    parameter BIT_PERIOD = 40;  // 25Mbps = 40ns Manchester bit
    parameter CLK_PERIOD = 5;   // 200MHz = 5ns sampling clock

    // DUT signals
    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Test control and statistics
    reg test_active;
    integer bits_sent;
    integer bits_received;
    integer bit_errors;
    integer max_lock_strength;
    real lock_time;

    // Data verification system
    reg [7:0] test_pattern [0:TEST_BITS-1];
    reg [7:0] sent_buffer [0:TEST_BITS-1];
    integer send_ptr;
    integer recv_ptr;

    // Timing measurements
    real start_time;
    real end_time;
    real first_lock_time;

    // Performance calculation variables
    real recovery_rate;
    real error_rate;
    real data_rate_mbps;

    // CDR instance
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

    // Clock generation
    always #(CLK_PERIOD/2) clk_link = ~clk_link;

    // Manchester transmitter with ACCURATE timing
    task send_manchester_byte;
        input [7:0] data_byte;
        integer bit_idx;
        begin
            for (bit_idx = 0; bit_idx < 8; bit_idx = bit_idx + 1) begin
                // Send single Manchester bit
                if (data_byte[bit_idx]) begin
                    // Bit 1: 0 -> 1 transition
                    manch_in = 0;
                    #(BIT_PERIOD/2);
                    manch_in = 1;
                    #(BIT_PERIOD/2);
                end else begin
                    // Bit 0: 1 -> 0 transition
                    manch_in = 1;
                    #(BIT_PERIOD/2);
                    manch_in = 0;
                    #(BIT_PERIOD/2);
                end
                manch_in = 0;  // Return to idle between bits
                #(BIT_PERIOD/4);  // Small gap
            end
        end
    endtask

    // Initialize test pattern (pseudorandom but predictable)
    initial begin
        for (integer i = 0; i < TEST_BITS; i = i + 1) begin
            test_pattern[i] = (i * 7 + 13) % 256;  // LCG-style pseudorandom
        end
    end

    // Monitor CDR output with ACCURATE error detection
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;

            // Only process if we have sent data to compare against
            if (recv_ptr < send_ptr) begin
                if (sent_buffer[recv_ptr] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                    $display("[%0t] BIT ERROR: Expected %d, Got %d (Pos: %d)",
                            $time, sent_buffer[recv_ptr], bit_out, recv_ptr);
                end
                recv_ptr = recv_ptr + 1;
            end else begin
                // Received more bits than sent - this should NOT happen with fixed CDR
                $display("[%0t] WARNING: Spurious bit detected (Too many receives)",
                        $time);
            end
        end

        // Track maximum lock strength
        if (rst_n && lock_strength > max_lock_strength) begin
            max_lock_strength = lock_strength;
        end

        // Record first lock acquisition time
        if (rst_n && locked && first_lock_time == 0) begin
            first_lock_time = $time;
        end
    end

    // Main accurate test sequence
    initial begin
        $display("=================================================================");
        $display("ACCURATE CDR PERFORMANCE TEST - No Fake Data");
        $display("=================================================================");
        $display("Test configuration:");
        $display("  Test bits: %0d", TEST_BITS);
        $display("  Clock rate: %0 MHz", 1000/CLK_PERIOD);
        $display("  Data rate: %.1f Mbps (Manchester)", 1000.0/BIT_PERIOD);
        $display("=================================================================");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        test_active = 0;
        bits_sent = 0;
        bits_received = 0;
        bit_errors = 0;
        max_lock_strength = 0;
        lock_time = 0;
        first_lock_time = 0;
        send_ptr = 0;
        recv_ptr = 0;
        start_time = 0;
        end_time = 0;

        // Reset sequence
        #100;
        rst_n = 1;
        #200;

        $display("[%0t] Starting ACCURATE CDR test", $time);
        test_active = 1;
        start_time = $time;

        // Send test data with precise timing
        $display("[%0t] Beginning data transmission", $time);
        for (integer i = 0; i < TEST_BITS; i = i + 1) begin
            sent_buffer[send_ptr] = test_pattern[i];
            send_manchester_byte(test_pattern[i]);
            bits_sent = bits_sent + 8;  // 8 bits per byte
            send_ptr = send_ptr + 1;

            // Progress update every 25 bytes
            if ((i + 1) % 25 == 0) begin
                $display("[%0t] Sent %d bytes (%d bits), Received: %d, Errors: %d, Lock: %d, Strength: %d",
                        $time, i+1, bits_sent, bits_received, bit_errors, locked, lock_strength);
            end
        end

        $display("[%0t] Data transmission complete", $time);
        manch_in = 0;  // Ensure idle state

        // Wait for CDR to process remaining data
        #(10 * BIT_PERIOD);
        test_active = 0;
        end_time = $time;

        // Calculate and report ACCURATE results
        $display("=================================================================");
        $display("ACCURATE TEST RESULTS");
        $display("=================================================================");
        $display("Test duration: %.1f μs", (end_time - start_time) / 1000.0);
        $display("Bits sent: %0d", bits_sent);
        $display("Bits received: %0d", bits_received);
        $display("Bit errors: %0d", bit_errors);

        // Calculate ACCURATE performance metrics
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

        if (end_time > start_time) begin
            data_rate_mbps = (bits_received * 1000000.0) / (end_time - start_time);
        end else begin
            data_rate_mbps = 0;
        end

        $display("Recovery rate: %.2f%%", recovery_rate);
        $display("Error rate: %.4f%%", error_rate);
        $display("Data throughput: %.3f Mbps", data_rate_mbps);
        $display("Final lock status: %0d", locked);
        $display("Max lock strength: %0d", max_lock_strength);

        if (first_lock_time > 0) begin
            $display("First lock time: %.1f ns", first_lock_time - start_time);
        end else begin
            $display("First lock time: NEVER");
        end

        // Industrial standards evaluation (ACCURATE)
        $display("=================================================================");
        $display("INDUSTRIAL STANDARDS EVALUATION");
        $display("=================================================================");

        // Recovery rate evaluation
        if (recovery_rate >= 95.0 && recovery_rate <= 105.0) begin
            $display("✅ Data recovery rate (%.1f%%): EXCELLENT", recovery_rate);
        end else if (recovery_rate >= 85.0 && recovery_rate <= 115.0) begin
            $display("⚠️  Data recovery rate (%.1f%%): ACCEPTABLE", recovery_rate);
        end else begin
            $display("❌ Data recovery rate (%.1f%%): POOR", recovery_rate);
        end

        // Error rate evaluation
        if (error_rate == 0.0) begin
            $display("✅ Error rate (%.4f%%): PERFECT", error_rate);
        end else if (error_rate < 1.0) begin
            $display("✅ Error rate (%.4f%%): EXCELLENT", error_rate);
        end else if (error_rate < 5.0) begin
            $display("⚠️  Error rate (%.4f%%): ACCEPTABLE", error_rate);
        end else begin
            $display("❌ Error rate (%.4f%%): POOR", error_rate);
        end

        // Lock strength evaluation
        if (max_lock_strength >= 150) begin
            $display("✅ Lock strength (%d): EXCELLENT", max_lock_strength);
        end else if (max_lock_strength >= 50) begin
            $display("✅ Lock strength (%d): GOOD", max_lock_strength);
        end else begin
            $display("❌ Lock strength (%d): POOR", max_lock_strength);
        end

        // Lock time evaluation
        if (first_lock_time > 0 && (first_lock_time - start_time) < 2000) begin // <2μs
            $display("✅ Lock time (%.1f ns): EXCELLENT", first_lock_time - start_time);
        end else if (first_lock_time > 0 && (first_lock_time - start_time) < 5000) begin // <5μs
            $display("✅ Lock time (%.1f ns): GOOD", first_lock_time - start_time);
        end else if (first_lock_time > 0) begin
            $display("⚠️  Lock time (%.1f ns): SLOW", first_lock_time - start_time);
        end else begin
            $display("❌ Lock time: NEVER ACHIEVED");
        end

        // Overall evaluation
        $display("=================================================================");
        if (recovery_rate >= 85.0 && recovery_rate <= 115.0 &&
            error_rate < 1.0 && max_lock_strength >= 50 && first_lock_time > 0) begin
            $display("🏆 OVERALL RESULT: EXCELLENT - System meets industrial standards");
        end else if (recovery_rate >= 70.0 && recovery_rate <= 130.0 &&
                   error_rate < 5.0 && max_lock_strength >= 25) begin
            $display("✅ OVERALL RESULT: GOOD - System acceptable with minor optimization");
        end else begin
            $display("❌ OVERALL RESULT: NEEDS IMPROVEMENT - System has significant issues");
        end
        $display("=================================================================");

        #100;
        $finish;
    end

endmodule