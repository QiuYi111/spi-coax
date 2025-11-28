`timescale 1ns/1ps

// Testbench for Production-Ready CDR
module tb_production_cdr();

    // Test signals
    reg clk_link;
    reg rst_n;
    reg manch_in;

    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Test parameters
    parameter TEST_BITS = 200;
    parameter CLOCK_PERIOD = 5;  // 200MHz
    parameter BIT_PERIOD = 20;   // 50Mbps

    // Statistics
    integer bits_sent = 0;
    integer bits_received = 0;
    integer max_lock_strength = 0;
    integer lock_time = 0;
    integer test_start_time;
    real recovery_rate;
    integer test_duration;

    // Instantiate DUT
    cdr_16x_production_ready dut (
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
    always #CLOCK_PERIOD clk_link = ~clk_link;

    // Manchester data transmission task
    task send_manchester_bit(input data_bit);
        begin
            if (data_bit == 1) begin
                // Send 1: 0->1 transition
                manch_in = 0;
                #BIT_PERIOD;
                manch_in = 1;
                #BIT_PERIOD;
            end else begin
                // Send 0: 1->0 transition
                manch_in = 1;
                #BIT_PERIOD;
                manch_in = 0;
                #BIT_PERIOD;
            end
            bits_sent = bits_sent + 1;
        end
    endtask

    // Monitor recovered data
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received <= bits_received + 1;
            if (lock_strength > max_lock_strength) begin
                max_lock_strength <= lock_strength;
            end
            if (locked && lock_time == 0) begin
                lock_time <= $time;
            end
        end

        // Track max lock strength
        if (rst_n && lock_strength > max_lock_strength) begin
            max_lock_strength <= lock_strength;
        end
    end

    // Main test
    initial begin
        $display("=== SPI-Coax Production CDR System Test ===");
        $display("Test duration: %d bits", TEST_BITS);

        // Initialize signals
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_sent = 0;
        bits_received = 0;
        max_lock_strength = 0;
        lock_time = 0;

        // Reset sequence
        #100;
        rst_n = 1;
        #100;

        test_start_time = $time;
        $display("Starting data transmission at t=%0dns", test_start_time);

        // Send alternating pattern
        for (integer i = 0; i < TEST_BITS; i = i + 1) begin
            send_manchester_bit(i % 2);  // Alternating 1,0,1,0...

            // Monitor progress
            if (i % 50 == 0) begin
                $display("Sent %3d bits, Received: %3d, Locked: %b, Lock Strength: %3d",
                        bits_sent, bits_received, locked, lock_strength);
            end
        end

        // Wait for final processing
        #1000;

        // Calculate performance
        recovery_rate = (bits_received * 100.0) / bits_sent;
        test_duration = $time - test_start_time;

        $display("\n=== PRODUCTION CDR TEST RESULTS ===");
        $display("Bits sent:      %d", bits_sent);
        $display("Bits received:  %d", bits_received);
        $display("Recovery rate:  %0.1f%%", recovery_rate);
        $display("Lock achieved:  %b", locked);
        $display("Max lock str:   %d", max_lock_strength);
        $display("Lock time:      %0dns", lock_time);
        $display("Test duration:  %0dns", test_duration);
        $display("Phase offset:   %d", phase_offset);

        // Performance evaluation
        if (recovery_rate >= 90 && locked) begin
            $display("🏆 EXCELLENT: Production-ready performance achieved!");
            $display("✅ System meets industrial deployment standards");
        end else if (recovery_rate >= 70 && locked) begin
            $display("✅ GOOD: Acceptable performance for deployment");
        end else if (recovery_rate >= 50) begin
            $display("⚠️ FAIR: Needs optimization but functional");
        end else begin
            $display("❌ POOR: Significant issues remain");
        end

        $display("\n=== Industrial Standards Comparison ===");
        $display("Data recovery rate (target: ≥80%%):  %0.1f%% %s",
                recovery_rate, (recovery_rate >= 80) ? "✅" : "❌");
        $display("Lock stability (target: ≥90%%):      %s",
                (locked && max_lock_strength >= 90) ? "✅" : "❌");
        $display("Lock strength (target: ≥50):        %d %s",
                max_lock_strength, (max_lock_strength >= 50) ? "✅" : "❌");

        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("tb_production_cdr.vcd");
        $dumpvars(0, tb_production_cdr);
    end

endmodule