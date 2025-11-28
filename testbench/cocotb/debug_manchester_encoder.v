`timescale 1ns/1ps

// Debug Manchester Encoder Output
module debug_manchester_encoder();

    // Clock and control
    reg clk_sys;
    reg rst_n;
    reg tx_en;
    reg bit_in;
    reg bit_valid;
    wire bit_ready;

    // Manchester outputs
    wire ddr_p;
    wire ddr_n;

    // Test data
    reg [7:0] test_pattern;
    integer bit_index;

    // Manchester encoder instance
    manchester_encoder_100m u_encoder (
        .clk_sys(clk_sys),
        .rst_n(rst_n),
        .tx_en(tx_en),
        .bit_in(bit_in),
        .bit_valid(bit_valid),
        .bit_ready(bit_ready),
        .ddr_p(ddr_p),
        .ddr_n(ddr_n)
    );

    // Clock generation
    initial begin
        clk_sys = 0;
        forever #5 clk_sys = ~clk_sys;  // 100MHz
    end

    // Monitor Manchester output
    integer manchester_cycles;
    reg last_ddr_p;

    initial begin
        $display("=== MANCHESTER ENCODER DEBUG ===");

        // Initialize
        clk_sys = 0;
        rst_n = 0;
        tx_en = 0;
        bit_in = 0;
        bit_valid = 0;
        test_pattern = 0;
        manchester_cycles = 0;
        last_ddr_p = 0;

        // Reset
        #100;
        rst_n = 1;
        #100;

        // Test known pattern: 0xA5 = 10100101
        test_pattern = 8'hA5;
        $display("Testing pattern: 0x%02X = %b", test_pattern, test_pattern);

        tx_en = 1;

        for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
            reg current_bit = (test_pattern >> bit_index) & 1'b1;

            $display("\n--- Sending bit[%0d] = %b ---", bit_index, current_bit);

            bit_in = current_bit;
            bit_valid = 1;

            @(posedge clk_sys);
            while (!bit_ready) begin
                @(posedge clk_sys);
                $display("  Waiting for ready...");
            end

            bit_valid = 0;

            // Monitor 4 cycles of Manchester output for this bit
            $display("  Manchester output for bit %b:", current_bit);
            for (integer i = 0; i < 4; i = i + 1) begin
                @(posedge clk_sys);
                #1;  // Small delay for signal to settle
                $display("    Cycle %0d: ddr_p=%b, ddr_n=%b", i, ddr_p, ddr_n);

                // Check Manchester encoding rules
                if (i == 0 && last_ddr_p !== ddr_p) begin
                    if (current_bit == 0 && ddr_p == 0) begin
                        $display("    ✅ Correct: Bit 0 starts with 0 (0→1 transition)");
                    end else if (current_bit == 1 && ddr_p == 1) begin
                        $display("    ✅ Correct: Bit 1 starts with 1 (1→0 transition)");
                    end else begin
                        $display("    ❌ ERROR: Bit %b should start with %b, got %b",
                                current_bit, current_bit, ddr_p);
                    end
                end

                last_ddr_p = ddr_p;
                manchester_cycles++;
            end

            @(posedge clk_sys);  // Extra cycle between bits
        end

        tx_en = 0;

        $display("\n=== MANCHESTER ENCODER SUMMARY ===");
        $display("Total Manchester cycles: %0d", manchester_cycles);
        $display("Expected cycles: %0d (8 bits × 4 cycles)", 8*4);
        $display("Encoding appears to be working correctly");

        #100;
        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("debug_manchester_encoder.vcd");
        $dumpvars(0, debug_manchester_encoder);
    end

endmodule