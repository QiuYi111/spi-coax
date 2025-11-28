`timescale 1ns/1ps
// Test original CDR algorithm

module test_original_cdr();

    reg clk_link;
    reg rst_n;
    reg manch_in;
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [3:0] phase_offset;
    wire [7:0] lock_strength;

    integer bits_sent;
    integer bits_received;
    integer bit_errors;

    // Test data
    reg [7:0] test_data [0:9];
    integer data_index;
    integer recv_ptr;

    cdr_16x_original_fixed u_cdr (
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

    // Manchester encoder
    task send_manchester_bit;
        input [7:0] data_bit;
        begin
            if (data_bit[0]) begin
                // Bit 1: 0 -> 1
                manch_in = 0;
                #10;
                manch_in = 1;
                #10;
                manch_in = 0;
            end else begin
                // Bit 0: 1 -> 0
                manch_in = 1;
                #10;
                manch_in = 0;
                #10;
                manch_in = 0;
            end
        end
    endtask

    always @(posedge clk_link) begin
        if (rst_n && bit_valid) begin
            bits_received = bits_received + 1;

            if (recv_ptr < bits_sent) begin
                if (test_data[recv_ptr] !== bit_out) begin
                    bit_errors = bit_errors + 1;
                end
                recv_ptr = recv_ptr + 1;
            end
        end
    end

    initial begin
        $display("=== Original CDR Test ===");

        // Initialize
        clk_link = 0;
        rst_n = 0;
        manch_in = 0;
        bits_sent = 0;
        bits_received = 0;
        bit_errors = 0;
        recv_ptr = 0;

        // Test data
        test_data[0] = 8'h00;
        test_data[1] = 8'h01;
        test_data[2] = 8'h02;
        test_data[3] = 8'h03;
        test_data[4] = 8'h04;
        test_data[5] = 8'h05;
        test_data[6] = 8'h06;
        test_data[7] = 8'h07;
        test_data[8] = 8'h08;
        test_data[9] = 8'h09;

        #100;
        rst_n = 1;
        #100;

        $display("[%0t] Sending 10 test bits", $time);

        // Send test data
        data_index = 0;
        while (data_index < 10) begin
            send_manchester_bit(test_data[data_index]);
            bits_sent = bits_sent + 1;
            data_index = data_index + 1;
        end

        #5000;

        $display("=== RESULTS ===");
        $display("Bits sent: %d", bits_sent);
        $display("Bits received: %d", bits_received);
        $display("Bit errors: %d", bit_errors);

        real recovery_rate, error_rate;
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

        $display("Recovery rate: %.1f%%", recovery_rate);
        $display("Error rate: %.1f%%", error_rate);

        if (recovery_rate >= 50.0 && recovery_rate <= 150.0 && error_rate < 20.0) begin
            $display("✅ GOOD: Reasonable performance");
        end else begin
            $display("❌ POOR: Performance issues");
        end

        #100;
        $finish;
    end

endmodule