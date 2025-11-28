// Investigate why CDR fails on "perfect" Manchester patterns
`timescale 1ns/1ps

module investigate_cdr_behavior();

    // System parameters
    parameter CLK_PERIOD = 5;        // 200MHz CDR clock
    parameter MANCH_BIT_PERIOD = 20; // 50Mbps Manchester

    // Test signals
    reg clk_link;
    reg rst_n;
    reg manch_in;

    // CDR outputs
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [7:0] lock_strength;
    wire [3:0] phase_offset;

    // Monitoring
    integer cycle_count;
    integer quality_history[0:100];
    integer history_index;

    // CDR instance
    cdr_16x_production_ready cdr (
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

    // Test sequence
    initial begin
        $display("=== CDR BEHAVIOR INVESTIGATION ===");

        // Initialize
        rst_n = 0;
        manch_in = 0;
        cycle_count = 0;
        history_index = 0;

        #(CLK_PERIOD * 20);
        rst_n = 1;
        #(CLK_PERIOD * 50);

        // Test 1: Send 0x55 Manchester (should work)
        $display("\n[Test 1] Sending 0x55 Manchester (01010101)");
        send_manchester_byte(8'h55);
        monitor_cdr_response(200, "0x55");

        // Reset CDR
        $display("\n[Reset] Resetting CDR for next test");
        rst_n = 0;
        #(CLK_PERIOD * 10);
        rst_n = 1;
        #(CLK_PERIOD * 50);

        // Test 2: Send 0x00 Manchester (should fail)
        $display("\n[Test 2] Sending 0x00 Manchester (00000000)");
        send_manchester_byte(8'h00);
        monitor_cdr_response(200, "0x00");

        // Reset CDR
        rst_n = 0;
        #(CLK_PERIOD * 10);
        rst_n = 1;
        #(CLK_PERIOD * 50);

        // Test 3: Send 0xFF Manchester (should fail)
        $display("\n[Test 3] Sending 0xFF Manchester (11111111)");
        send_manchester_byte(8'hFF);
        monitor_cdr_response(200, "0xFF");

        $finish;
    end

    // Send Manchester byte
    task send_manchester_byte;
        input [7:0] data_byte;
        reg [1:0] manch_pair;
        integer i;
        begin
            $display("  Encoding 0x%02h to Manchester:", data_byte);
            for (i = 7; i >= 0; i = i - 1) begin
                // Manchester encode
                manch_pair = (data_byte[i]) ? 2'b01 : 2'b10;

                // Send first half
                manch_in = manch_pair[1];
                #(MANCH_BIT_PERIOD/2);

                // Send second half
                manch_in = manch_pair[0];
                #(MANCH_BIT_PERIOD/2);

                $display("    Bit %0d (%0b): %0b%0b", 7-i, data_byte[i], manch_pair[1], manch_pair[0]);
            end
        end
    endtask

    // Monitor CDR response
    task monitor_cdr_response;
        input integer cycles;
        input [31:0] test_name;
        integer i;
        begin
            $display("  Monitoring CDR response for %0d cycles:", cycles);
            for (i = 0; i < cycles; i = i + 1) begin
                @(posedge clk_link);
                cycle_count = cycle_count + 1;

                if (cycle_count % 50 == 0) begin
                    quality_history[history_index] = lock_strength;
                    history_index = (history_index + 1) % 100;

                    $display("    Cycle %0d: Locked=%0b, Strength=%0d, Phase=%0d",
                             cycle_count, locked, lock_strength, phase_offset);
                end
            end

            $display("  Final state for %0s: Locked=%0b, Strength=%0d, Phase=%0d",
                     test_name, locked, lock_strength, phase_offset);

            // Analyze quality trends
            analyze_quality_trends(test_name);
        end
    endtask

    // Analyze quality trends
    task analyze_quality_trends;
        input [31:0] test_name;
        integer i, sum, avg, max, min;
        begin
            sum = 0;
            max = 0;
            min = 255;

            for (i = 0; i < history_index; i = i + 1) begin
                sum = sum + quality_history[i];
                if (quality_history[i] > max) max = quality_history[i];
                if (quality_history[i] < min) min = quality_history[i];
            end

            if (history_index > 0) begin
                avg = sum / history_index;
                $display("  Quality analysis for %0s:", test_name);
                $display("    Average strength: %0d", avg);
                $display("    Max strength: %0d", max);
                $display("    Min strength: %0d", min);
                $display("    Samples: %0d", history_index);

                if (avg < 20) begin
                    $display("    ❌ POOR: Average quality too low for locking");
                end else if (avg < 100) begin
                    $display("    ⚠️  MARGINAL: Quality varies significantly");
                end else begin
                    $display("    ✅ GOOD: Consistent high quality");
                end
            end
        end
    endtask

    // Monitor transitions and CDR behavior
    reg prev_manch_in;
    always @(posedge clk_link) begin
        if (manch_in !== prev_manch_in) begin
            $display("Time %0t: Manchester transition %0b→%0b (CDR Strength: %0d, Locked: %0b)",
                     $time, prev_manch_in, manch_in, lock_strength, locked);
        end
        prev_manch_in = manch_in;
    end

endmodule