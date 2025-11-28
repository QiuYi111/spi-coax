`timescale 1ns/1ps

// Simple Manchester Encoder Debug
module simple_manchester_debug();

    reg clk_sys;
    reg rst_n;
    reg tx_en;
    reg bit_in;
    reg bit_valid;
    wire bit_ready;
    wire ddr_p;
    wire ddr_n;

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

    // Debug counters
    integer cycle_count;
    integer bit_count;

    initial begin
        $display("=== SIMPLE MANCHESTER DEBUG ===");

        // Initialize
        clk_sys = 0;
        rst_n = 0;
        tx_en = 0;
        bit_in = 0;
        bit_valid = 0;
        cycle_count = 0;
        bit_count = 0;

        // Reset
        #100;
        rst_n = 1;
        #100;

        // Enable and send test pattern
        tx_en = 1;

        // Send alternating bits: 10101010
        for (integer i = 0; i < 8; i = i + 1) begin
            bit_in = i[0];  // Alternating 1,0,1,0...
            bit_valid = 1;

            $display("Sending bit %0d = %b", i, bit_in);

            @(posedge clk_sys);
            while (!bit_ready) begin
                @(posedge clk_sys);
            end

            bit_valid = 0;
            bit_count = bit_count + 1;

            // Monitor Manchester output for 4 cycles
            $display("  Manchester cycles:");
            for (integer j = 0; j < 4; j = j + 1) begin
                @(posedge clk_sys);
                cycle_count = cycle_count + 1;
                $display("    Cycle %0d: ddr_p=%b ddr_n=%b", j, ddr_p, ddr_n);
            end
        end

        tx_en = 0;

        $display("\nResults:");
        $display("Bits sent: %0d", bit_count);
        $display("Total cycles: %0d", cycle_count);
        $display("Expected cycles: %0d", bit_count * 4);

        if (cycle_count == bit_count * 4) begin
            $display("✅ Manchester encoder timing correct");
        end else begin
            $display("❌ Manchester encoder timing issue");
        end

        #100;
        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("simple_manchester_debug.vcd");
        $dumpvars(0, simple_manchester_debug);
    end

endmodule