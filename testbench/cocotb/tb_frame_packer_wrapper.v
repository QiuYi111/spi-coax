// ============================================================================
// Simple Testbench Wrapper for Frame Packer
// ============================================================================

`timescale 1ns/1ps

module tb_frame_packer_wrapper;

    // Clocks
    reg clk_spi;
    reg clk_sys;
    reg rst_n;

    // Signals to/from frame_packer_100m
    wire [31:0] din;
    reg        din_valid;
    wire       tx_bit;
    wire       tx_bit_valid;
    reg        tx_bit_ready;
    wire [7:0] frame_count;

    // Instantiate the frame packer
    frame_packer_100m u_frame_packer (
        .clk_spi      (clk_spi),
        .clk_sys      (clk_sys),
        .rst_n        (rst_n),
        .din          (din),
        .din_valid    (din_valid),
        .tx_bit       (tx_bit),
        .tx_bit_valid (tx_bit_valid),
        .tx_bit_ready (tx_bit_ready),
        .frame_count  (frame_count)
    );

    // Generate clocks
    initial begin
        clk_spi = 0;
        #15.625; // 64MHz period
        forever #7.8125 clk_spi = ~clk_spi; // 50% duty cycle
    end

    initial begin
        clk_sys = 0;
        #10; // 100MHz period
        forever #5 clk_sys = ~clk_sys;
    end

    // Ready signal simulation (always ready)
    initial begin
        tx_bit_ready = 1;
    end

endmodule