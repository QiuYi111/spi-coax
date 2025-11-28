`timescale 1ns/1ps
// Simple CDR validation test to check if CDR really outputs spurious data

module simple_cdr_validation();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    // Simple counters
    integer total_bit_valids = 0;
    integer valid_bits_during_transmission = 0;
    integer valid_bits_after_transmission = 0;
    integer transmission_active = 0;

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

    always #(2.5) clk_link = ~clk_link;  // 200MHz

    // Monitor bit_valid signals
    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bit_valids = total_bit_valids + 1;

            if (transmission_active) begin
                valid_bits_during_transmission = valid_bits_during_transmission + 1;
            end else begin
                valid_bits_after_transmission = valid_bits_after_transmission + 1;
            end
        end
    end

    initial begin
        $display("=== Simple CDR Validation Test ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        transmission_active = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Sending simple Manchester pattern", $time);
        transmission_active = 1;

        // Send a few known Manchester bits
        repeat (10) begin
            // Bit 1: 0 -> 1
            manch_in = 0;
            #10;
            manch_in = 1;
            #10;
            manch_in = 0;

            // Bit 0: 1 -> 0
            manch_in = 1;
            #10;
            manch_in = 0;
            #10;
            manch_in = 0;
        end

        transmission_active = 0;
        $display("[%0t] Transmission complete", $time);

        // Wait for a while to see if CDR outputs spurious bits
        #5000;

        $display("=== TEST RESULTS ===");
        $display("Total bit_valid pulses: %d", total_bit_valids);
        $display("Valid bits during transmission: %d", valid_bits_during_transmission);
        $display("Valid bits after transmission: %d", valid_bits_after_transmission);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        if (valid_bits_after_transmission == 0) begin
            $display("✅ PASS: No spurious output detected");
        end else begin
            $display("❌ FAIL: %d spurious outputs detected", valid_bits_after_transmission);
        end

        #100;
        $finish;
    end

endmodule