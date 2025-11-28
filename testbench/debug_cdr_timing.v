`timescale 1ns/1ps
// Debug CDR timing to understand spurious outputs

module debug_cdr_timing();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    integer total_bits = 0;
    integer transmission_bits = 0;
    integer post_transmission_bits = 0;
    real transmission_end_time = 0;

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

    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            total_bits = total_bits + 1;

            if ($time < transmission_end_time) begin
                transmission_bits = transmission_bits + 1;
            end else begin
                post_transmission_bits = post_transmission_bits + 1;
            end
        end
    end

    initial begin
        $display("=== CDR Timing Debug Test ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        total_bits = 0;
        transmission_bits = 0;
        post_transmission_bits = 0;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Starting controlled Manchester transmission", $time);

        // Send known pattern
        repeat (20) begin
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

        transmission_end_time = $time;
        $display("[%0t] Transmission complete", $time);

        // Wait much longer to see spurious outputs
        #10000;

        $display("=== TIMING ANALYSIS ===");
        $display("Total bit_valid pulses: %d", total_bits);
        $display("Bits during transmission: %d", transmission_bits);
        $display("Bits after transmission: %d", post_transmission_bits);
        $display("Spurious output ratio: %.2f%%", (post_transmission_bits * 100.0) / total_bits);
        $display("Final lock status: %d", locked);
        $display("Final lock strength: %d", lock_strength);

        if (post_transmission_bits <= 2) begin
            $display("✅ GOOD: Spurious outputs controlled");
        end else begin
            $display("❌ POOR: Too many spurious outputs (%d)", post_transmission_bits);
        end

        #100;
        $finish;
    end

endmodule