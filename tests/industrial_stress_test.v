// ============================================================================
// Industrial-Stress Test for Production-Ready CDR
// ============================================================================
// Comprehensive testing including jitter, noise, and edge cases
`timescale 1ns/1ps

module industrial_stress_test();

    // Test parameters
    parameter CLK_PERIOD = 5;  // 200MHz = 5ns
    parameter MANCH_BIT_PERIOD = 20;  // 50MHz = 20ns (4 clocks per bit)

    // Test control
    reg clk_link;
    reg rst_n;
    reg manch_in;

    // Device outputs
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Test monitoring
    integer test_phase;
    integer bit_count;
    integer error_count;
    integer recovered_bits;
    integer locked_cycles;
    integer i;
    integer test_bit;  // Renamed from 'bit' to avoid reserved word
    integer jitter_test;
    integer pattern;
    integer repeat_count;

    // Test data pattern
    reg [7:0] test_pattern [0:127];
    integer pattern_index;

    // Manchester encoder
    task manchester_encode;
        input data_bit;
        output [1:0] manch_bits;
        begin
            if (data_bit)
                manch_bits = 2'b01;  // 1 -> 01
            else
                manch_bits = 2'b10;  // 0 -> 10
        end
    endtask

    // jitter injection
    real jitter_amount;
    reg [31:0] jitter_counter;

    // Device under test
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
    initial begin
        clk_link = 0;
        forever #(CLK_PERIOD/2) clk_link = ~clk_link;
    end

    // Test sequence controller
    initial begin
        $display("=== Industrial Stress Test Starting ===");
        $display("Time: %0t", $time);

        // Initialize
        rst_n = 0;
        manch_in = 0;
        test_phase = 0;
        bit_count = 0;
        error_count = 0;
        recovered_bits = 0;
        locked_cycles = 0;
        pattern_index = 0;
        jitter_amount = 0.0;
        jitter_counter = 0;

        // Create comprehensive test pattern
        for (i = 0; i < 128; i = i + 1) begin
            test_pattern[i] = i[7:0];  // Sequential pattern
        end

        // Reset sequence
        #(CLK_PERIOD * 10);
        rst_n = 1;
        #(CLK_PERIOD * 20);

        // Phase 1: Basic lock acquisition test
        $display("\n[Phase 1] Basic Lock Acquisition Test");
        test_phase = 1;
        test_basic_locking();

        // Phase 2: Long consecutive pattern test
        $display("\n[Phase 2] Long Pattern Test (1000 bits)");
        test_phase = 2;
        test_long_pattern();

        // Phase 3: Jitter tolerance test
        $display("\n[Phase 3] Jitter Tolerance Test");
        test_phase = 3;
        test_jitter_tolerance();

        // Phase 4: Signal loss recovery test
        $display("\n[Phase 4] Signal Loss Recovery Test");
        test_phase = 4;
        test_signal_loss_recovery();

        // Phase 5: Edge case patterns test
        $display("\n[Phase 5] Edge Case Patterns Test");
        test_phase = 5;
        test_edge_patterns();

        // Test completion and results
        #(CLK_PERIOD * 100);
        test_complete();
    end

    // Task: Basic lock acquisition test
    task test_basic_locking;
        reg [7:0] test_byte;
        reg [1:0] manch_pair;
        begin
            $display("  Testing basic lock acquisition...");

            for (i = 0; i < 100; i = i + 1) begin
                test_byte = 8'h55;  // Alternating 01010101
                for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                    manchester_encode(test_byte[test_bit], manch_pair);

                    // Send first half of bit
                    manch_in = manch_pair[1];
                    #(MANCH_BIT_PERIOD/2);

                    // Send second half of bit
                    manch_in = manch_pair[0];
                    #(MANCH_BIT_PERIOD/2);
                end
            end

            $display("  Lock strength after basic test: %0d", lock_strength);
            $display("  Locked status: %0b", locked);
        end
    endtask

    // Task: Long pattern test
    task test_long_pattern;
        reg [7:0] test_byte;
        reg [1:0] manch_pair;
        begin
            $display("  Sending 1000-bit test pattern...");

            for (i = 0; i < 125; i = i + 1) begin
                test_byte = test_pattern[i % 128];
                for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                    manchester_encode(test_byte[test_bit], manch_pair);

                    manch_in = manch_pair[1];
                    #(MANCH_BIT_PERIOD/2);
                    manch_in = manch_pair[0];
                    #(MANCH_BIT_PERIOD/2);

                    bit_count = bit_count + 1;
                    if (locked) locked_cycles = locked_cycles + 1;
                end
            end

            $display("  Total bits sent: %0d", bit_count);
            $display("  Locked cycles: %0d", locked_cycles);
            $display("  Lock stability: %0.2f%%", (locked_cycles * 100.0) / bit_count);
        end
    endtask

    // Task: Jitter tolerance test
    task test_jitter_tolerance;
        reg [7:0] test_byte;
        reg [1:0] manch_pair;
        real jitter_offset;
        begin
            $display("  Testing jitter tolerance...");

            for (jitter_test = 0; jitter_test < 3; jitter_test = jitter_test + 1) begin
                case (jitter_test)
                    0: jitter_amount = 0.5;  // ±0.5ns jitter
                    1: jitter_amount = 1.0;  // ±1.0ns jitter
                    2: jitter_amount = 2.0;  // ±2.0ns jitter
                endcase

                $display("    Testing with ±%.1fns jitter...", jitter_amount);

                for (i = 0; i < 50; i = i + 1) begin
                    test_byte = 8'hAA;  // 10101010
                    for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                        manchester_encode(test_byte[test_bit], manch_pair);

                        // Apply jitter to timing
                        jitter_offset = ($random % 1000) / 1000.0 * jitter_amount - (jitter_amount / 2.0);

                        manch_in = manch_pair[1];
                        #(MANCH_BIT_PERIOD/2 + jitter_offset);
                        manch_in = manch_pair[0];
                        #(MANCH_BIT_PERIOD/2 - jitter_offset);
                    end
                end

                $display("    Lock strength after jitter test: %0d", lock_strength);
                if (lock_strength < 5) begin
                    $display("    WARNING: Lock degraded significantly");
                end
            end
        end
    endtask

    // Task: Signal loss and recovery test
    task test_signal_loss_recovery;
        reg [7:0] test_byte;
        reg [1:0] manch_pair;
        begin
            $display("  Testing signal loss and recovery...");

            // Send normal data first
            for (i = 0; i < 20; i = i + 1) begin
                test_byte = 8'h55;
                for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                    manchester_encode(test_byte[test_bit], manch_pair);
                    manch_in = manch_pair[1];
                    #(MANCH_BIT_PERIOD/2);
                    manch_in = manch_pair[0];
                    #(MANCH_BIT_PERIOD/2);
                end
            end

            // Signal loss (no transitions)
            $display("    Simulating signal loss...");
            manch_in = 0;
            #(MANCH_BIT_PERIOD * 50);  // 50 bits of no signal

            $display("    Lock strength after signal loss: %0d", lock_strength);
            $display("    Locked status after signal loss: %0b", locked);

            // Signal recovery
            $display("    Testing signal recovery...");
            for (i = 0; i < 30; i = i + 1) begin
                test_byte = 8'h33;
                for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                    manchester_encode(test_byte[test_bit], manch_pair);
                    manch_in = manch_pair[1];
                    #(MANCH_BIT_PERIOD/2);
                    manch_in = manch_pair[0];
                    #(MANCH_BIT_PERIOD/2);
                end
            end

            $display("    Lock strength after recovery: %0d", lock_strength);
            $display("    Locked status after recovery: %0b", locked);
        end
    endtask

    // Task: Edge case patterns test
    task test_edge_patterns;
        reg [7:0] test_byte;
        reg [1:0] manch_pair;
        reg [7:0] edge_patterns[0:9];
        begin
            $display("  Testing edge case patterns...");

            // Define edge case patterns
            edge_patterns[0] = 8'h00;  // All zeros
            edge_patterns[1] = 8'hFF;  // All ones
            edge_patterns[2] = 8'h55;  // Alternating 0101
            edge_patterns[3] = 8'hAA;  // Alternating 1010
            edge_patterns[4] = 8'h81;  // 10000001
            edge_patterns[5] = 8'h7E;  // 01111110
            edge_patterns[6] = 8'h18;  // 00011000
            edge_patterns[7] = 8'hE7;  // 11100111
            edge_patterns[8] = 8'hC3;  // 11000011
            edge_patterns[9] = 8'h3C;  // 00111100

            for (pattern = 0; pattern < 10; pattern = pattern + 1) begin
                test_byte = edge_patterns[pattern];
                $display("    Testing pattern: 0x%02h", test_byte);

                for (repeat_count = 0; repeat_count < 10; repeat_count = repeat_count + 1) begin
                    for (test_bit = 7; test_bit >= 0; test_bit = test_bit - 1) begin
                        manchester_encode(test_byte[test_bit], manch_pair);
                        manch_in = manch_pair[1];
                        #(MANCH_BIT_PERIOD/2);
                        manch_in = manch_pair[0];
                        #(MANCH_BIT_PERIOD/2);
                    end
                end

                $display("      Lock strength: %0d", lock_strength);
                $display("      Phase offset: %0d", phase_offset);
            end
        end
    endtask

    // Test completion analysis
    task test_complete;
        real lock_stability;
        begin
            $display("\n=== INDUSTRIAL STRESS TEST RESULTS ===");
            $display("Test completed at time: %0t", $time);
            $display("Total bits transmitted: %0d", bit_count);
            $display("Final lock status: %0b", locked);
            $display("Final lock strength: %0d", lock_strength);
            $display("Final phase offset: %0d", phase_offset);

            if (bit_count > 0) begin
                lock_stability = (locked_cycles * 100.0) / bit_count;
                $display("Overall lock stability: %0.2f%%", lock_stability);

                // Industrial-grade quality assessment
                if (lock_stability >= 95.0 && lock_strength >= 50) begin
                    $display("✅ INDUSTRIAL-GRADE: Excellent performance");
                end else if (lock_stability >= 90.0 && lock_strength >= 30) begin
                    $display("✅ INDUSTRIAL-GRADE: Good performance");
                end else if (lock_stability >= 80.0 && lock_strength >= 20) begin
                    $display("⚠️  ACCEPTABLE: Meets minimum requirements");
                end else begin
                    $display("❌ FAIL: Does not meet industrial standards");
                end
            end

            $display("=== END OF INDUSTRIAL STRESS TEST ===");
            $finish;
        end
    endtask

    // Monitor bit valid outputs
    always @(posedge bit_valid) begin
        if (locked) begin
            recovered_bits = recovered_bits + 1;
        end
    end

    // Continuous lock monitoring
    always @(posedge clk_link) begin
        if (locked) begin
            locked_cycles = locked_cycles + 1;
        end
    end

    // Debug monitoring
    always @(posedge clk_link) begin
        if (test_phase > 0 && ($time % 1000 == 0)) begin
            $display("Time: %0t, Locked: %0b, Strength: %0d, Phase: %0d",
                     $time, locked, lock_strength, phase_offset);
        end
    end

endmodule