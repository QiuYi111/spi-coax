`timescale 1ns/1ps
// ============================================================================
// Corrected CDR Testbench - Accurate Performance Measurement
// ============================================================================
module tb_cdr_corrected;

    // Parameters
    parameter TEST_BITS = 200;
    parameter BIT_PERIOD = 40;  // 25Mbps = 40ns
    parameter CLK_PERIOD = 5;   // 200MHz = 5ns

    // Clock and reset
    reg clk_link;
    reg rst_n;

    // DUT signals
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Test data generation
    reg [7:0] test_data [0:TEST_BITS-1];
    reg [7:0] current_bit;
    reg bit_counter;
    reg tx_active;

    // Accurate statistics
    integer bits_sent;
    integer bits_received;
    integer bit_errors;
    integer max_lock_strength;
    integer lock_achieved;
    real lock_time;

    // Data comparison buffer
    reg [7:0] sent_data_queue [0:TEST_BITS-1];
    integer send_ptr;
    integer recv_ptr;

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

    // Initialize test data with known pattern
    initial begin
        for (integer i = 0; i < TEST_BITS; i = i + 1) begin
            test_data[i] = i % 8;  // Simple predictable pattern
        end
    end

    // Manchester transmitter task
    task send_manchester_bit;
        input [7:0] data_bit;
        begin
            // Send 0->1 for bit 1, 1->0 for bit 0 (Manchester)
            manch_in = 0;
            if (data_bit[0]) begin  // Bit 1: 0->1
                #(BIT_PERIOD/4);
                manch_in = 1;
                #(BIT_PERIOD/4);
            end else begin          // Bit 0: 1->0
                manch_in = 1;
                #(BIT_PERIOD/4);
                manch_in = 0;
                #(BIT_PERIOD/4);
            end
            // Return to idle
            manch_in = 0;
        end
    endtask

    // Monitor CDR output and perform accurate comparison
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;

            // Only compare if we actually sent data
            if (recv_ptr < send_ptr && recv_ptr < TEST_BITS) begin
                if (sent_data_queue[recv_ptr] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                    $display("ERROR at time %0t: Expected %d, Got %d",
                            $time, sent_data_queue[recv_ptr], bit_out);
                end
                recv_ptr = recv_ptr + 1;
            end
        end

        // Track lock strength accurately
        if (rst_n && lock_strength > max_lock_strength) begin
            max_lock_strength = lock_strength;
        end

        // Detect first lock
        if (rst_n && locked && !lock_achieved) begin
            lock_achieved = 1;
            lock_time = $time;
        end
    end

    // Main corrected test
    initial begin
        $display("=== CORRECTED CDR PERFORMANCE TEST ===");
        $display("Test bits: %0d", TEST_BITS);

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        tx_active = 0;
        bits_sent = 0;
        bits_received = 0;
        bit_errors = 0;
        max_lock_strength = 0;
        lock_achieved = 0;
        lock_time = 0;
        send_ptr = 0;
        recv_ptr = 0;

        // Reset sequence
        #100;
        rst_n = 1;
        #100;

        // Send test data
        $display("Starting data transmission at t=%0t", $time);
        tx_active = 1;

        for (integer i = 0; i < TEST_BITS; i = i + 1) begin
            sent_data_queue[i] = test_data[i];
            send_manchester_bit(test_data[i]);
            bits_sent = bits_sent + 1;
            send_ptr = i + 1;

            // Small gap between bits
            #BIT_PERIOD/4;

            // Status updates
            if (i % 50 == 49) begin
                $display("Sent %0d bits, Received: %0d, Locked: %0d, Lock Strength: %0d",
                        bits_sent, bits_received, locked, lock_strength);
            end
        end

        tx_active = 0;
        $display("Transmission complete at t=%0t", $time);

        // Wait for CDR to finish processing
        #(10 * BIT_PERIOD);

        // Final accurate results
        $display("\n=== CORRECTED TEST RESULTS ===");
        $display("Bits sent:              %0d", bits_sent);
        $display("Bits received:          %0d", bits_received);
        $display("Bit errors:             %0d", bit_errors);

        // Calculate accurate recovery rate
        real recovery_rate;
        real error_rate;
        if (bits_sent > 0) begin
            recovery_rate = (bits_received * 100.0) / bits_sent;
            error_rate = (bit_errors * 100.0) / bits_received;
        end else begin
            recovery_rate = 0;
            error_rate = 0;
        end

        $display("Recovery rate:          %.1f%%", recovery_rate);
        $display("Error rate:             %.3f%%", error_rate);
        $display("Lock achieved:          %0d", lock_achieved);
        $display("Max lock strength:      %0d", max_lock_strength);
        if (lock_achieved) begin
            $display("Lock time:             %.1fns", lock_time);
        end else begin
            $display("Lock time:             N/A");
        end

        // Realistic evaluation
        if (recovery_rate >= 90.0 && recovery_rate <= 110.0 && error_rate < 5.0 && max_lock_strength >= 100) begin
            $display("✅ EXCELLENT: System performing within realistic expectations");
        end else if (recovery_rate >= 80.0 && recovery_rate <= 120.0 && error_rate < 10.0) begin
            $display("⚠️  GOOD: Acceptable performance with some optimization needed");
        end else begin
            $display("❌ POOR: System has significant performance issues");
        end

        // Comparison with realistic standards
        $display("\n=== REALISTIC STANDARDS ===");
        $display("Data recovery rate (80-110%%): %.1f%% %s", recovery_rate,
                (recovery_rate >= 80.0 && recovery_rate <= 110.0) ? "✅" : "❌");
        $display("Error rate (<5%%):             %.3f%% %s", error_rate,
                (error_rate < 5.0) ? "✅" : "❌");
        $display("Lock strength (>100):         %0d %s", max_lock_strength,
                (max_lock_strength >= 100) ? "✅" : "❌");

        #100;
        $finish;
    end

endmodule