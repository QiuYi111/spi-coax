// ============================================================================
// RHS2116 Link Decoder - ECP5 Soft-LVDS Version
// ============================================================================
// Target: Lattice ECP5 with Soft-LVDS architecture
// Clocks:
//   - clk_100m: 100MHz system clock (SPI, frame processing)
//   - clk_200m: 200MHz CDR clock (16x oversampling)
//
// Key Architecture Changes:
//   1. Uses cdr_16x_digital for 4x better timing resolution
//   2. Proper clock domain crossing with CDC synchronization
//   3. Simplified data flow: CDR -> Frame Sync -> Async FIFO
//   4. Enhanced debug capabilities for performance validation
//
// Physical Layer Integration:
//   - LVDS receiver input (DS90LV012A or equivalent)
//   - Single-ended to differential conversion handled externally
// ============================================================================

module rhs2116_link_decoder_ecp5 (
    // Clocks and reset
    input  wire clk_100m,     // 100MHz system clock
    input  wire clk_200m,     // 200MHz CDR clock
    input  wire rst_n,

    // Physical interface (from LVDS receiver)
    input  wire manch_in,     // Manchester encoded input (from DS90LV012A)

    // Decoded output (clk_100m domain)
    output wire [31:0] data_out,
    output wire        data_valid,

    // Status outputs (clk_100m domain)
    output wire        cdr_locked,
    output wire        frame_error,
    output wire        sync_lost,

    // Enhanced debug outputs
    output wire [3:0]  cdr_phase,      // CDR sampling phase
    output wire [7:0]  cdr_lock_strength // CDR lock quality
);

    // ========================================================================
    // Clock Domain Crossing (CDC) Synchronization
    // ========================================================================
    // Synchronize control signals from 100MHz to 200MHz domain
    reg [2:0] rst_n_200m_sync;
    wire    rst_n_200m;

    always @(posedge clk_200m or negedge rst_n) begin
        if (!rst_n) begin
            rst_n_200m_sync <= 3'b000;
        end else begin
            rst_n_200m_sync <= {rst_n_200m_sync[1:0], 1'b1};
        end
    end

    assign rst_n_200m = rst_n_200m_sync[2];

    // ========================================================================
    // High-Performance CDR Module (200MHz domain)
    // ========================================================================
    wire        cdr_bit;
    wire        cdr_bit_valid;
    wire        cdr_locked_int;
    wire [3:0]  cdr_phase_int;
    wire [7:0]  cdr_lock_strength_int;

    cdr_16x_digital_simple u_cdr (
        .clk_link      (clk_200m),
        .rst_n         (rst_n_200m),
        .manch_in      (manch_in),
        .bit_out       (cdr_bit),
        .bit_valid     (cdr_bit_valid),
        .locked        (cdr_locked_int),
        .phase_offset  (cdr_phase_int),
        .lock_strength (cdr_lock_strength_int)
    );

    // ========================================================================
    // Frame Sync (200MHz domain - matching CDR output)
    // ========================================================================
    wire [31:0] frame_data;
    wire        frame_data_valid;
    wire        frame_error_int;
    wire        sync_lost_int;

    frame_sync_100m u_frame_sync (
        .clk_sys      (clk_200m),  // Running at 200MHz to match CDR
        .rst_n        (rst_n_200m),
        .bit_in       (cdr_bit),
        .bit_valid    (cdr_bit_valid),
        .data_out     (frame_data),
        .data_valid   (frame_data_valid),
        .frame_error  (frame_error_int),
        .sync_lost    (sync_lost_int)
    );

    // ========================================================================
    // Async FIFO (200MHz -> 100MHz CDC)
    // ========================================================================
    wire        fifo_full;
    wire        fifo_empty;
    wire [31:0] fifo_din;
    wire        fifo_wr_en;
    wire [31:0] fifo_dout;
    wire        fifo_rd_en;

    // FIFO write side (200MHz)
    assign fifo_din  = frame_data;
    assign fifo_wr_en = frame_data_valid;

    async_fifo_generic #(
        .DATA_WIDTH(32),
        .ADDR_WIDTH(4)  // 16 entries - sufficient for buffering
    ) u_async_fifo (
        // Write interface (200MHz)
        .clk_wr      (clk_200m),
        .rst_wr_n    (rst_n_200m),
        .din         (fifo_din),
        .wr_en       (fifo_wr_en),
        .full        (fifo_full),
        .almost_full(),

        // Read interface (100MHz)
        .clk_rd      (clk_100m),
        .rst_rd_n    (rst_n),
        .dout        (data_out),
        .rd_en       (fifo_rd_en),
        .empty       (fifo_empty),
        .valid       (data_valid)
    );

    // ========================================================================
    // FIFO Read Control (100MHz domain)
    // ========================================================================
    // Simple policy: always read when data available
    assign fifo_rd_en = !fifo_empty;

    // ========================================================================
    // Status Signal Synchronization (200MHz -> 100MHz)
    // ========================================================================
    // Use 2-stage synchronizers for metastability protection
    reg [1:0] cdr_locked_sync;
    reg [1:0] frame_error_sync;
    reg [1:0] sync_lost_sync;

    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) begin
            cdr_locked_sync   <= 2'b00;
            frame_error_sync  <= 2'b00;
            sync_lost_sync    <= 2'b00;
        end else begin
            cdr_locked_sync   <= {cdr_locked_sync[0],   cdr_locked_int};
            frame_error_sync  <= {frame_error_sync[0],  frame_error_int};
            sync_lost_sync    <= {sync_lost_sync[0],    sync_lost_int};
        end
    end

    // Edge detection for single-cycle pulses
    wire frame_error_pulse = frame_error_sync[1] && !frame_error_sync[0];
    wire sync_lost_pulse   = sync_lost_sync[1] && !sync_lost_sync[0];

    reg frame_error_reg, sync_lost_reg;

    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) begin
            frame_error_reg <= 1'b0;
            sync_lost_reg   <= 1'b0;
        end else begin
            // Latch error conditions
            if (frame_error_pulse) frame_error_reg <= 1'b1;
            if (sync_lost_pulse)   sync_lost_reg   <= 1'b1;
        end
    end

    // ========================================================================
    // Debug Signal Synchronization
    // ========================================================================
    reg [3:0] cdr_phase_sync;
    reg [7:0] cdr_lock_strength_sync;

    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) begin
            cdr_phase_sync        <= 4'b0;
            cdr_lock_strength_sync <= 8'b0;
        end else begin
            cdr_phase_sync        <= cdr_phase_int;
            cdr_lock_strength_sync <= cdr_lock_strength_int;
        end
    end

    // ========================================================================
    // Output Assignments
    // ========================================================================
    assign cdr_locked      = cdr_locked_sync[1];
    assign frame_error     = frame_error_reg;
    assign sync_lost       = sync_lost_reg;
    assign cdr_phase       = cdr_phase_sync;
    assign cdr_lock_strength = cdr_lock_strength_sync;

endmodule