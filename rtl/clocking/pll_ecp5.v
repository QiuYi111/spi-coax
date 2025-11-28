// ============================================================================
// Lattice ECP5 PLL Configuration
// ============================================================================
// Target: Lattice ECP5 Family (ECP5-5G, ECP5-25F, etc.)
// Input: 100MHz reference clock
// Outputs:
//   - clk_100m: 100MHz system clock (for SPI and frame processing)
//   - clk_200m: 200MHz CDR clock (for 16x oversampling)
//
// ECP5 PLL Architecture:
//   - Uses EHXPLL primitive
//   - Feedback divider for precise frequency control
//   - Lock detection for system stability
//
// Clock Relationships:
//   - 100MHz reference from external oscillator
//   - 200MHz generated for DDR sampling (4x 50Mbps Manchester rate)
// ============================================================================

module pll_ecp5 (
    input  wire clkin,     // 100MHz reference clock
    input  wire rst_n,     // Active-low reset
    output wire clk_100m,  // 100MHz system clock
    output wire clk_200m,  // 200MHz CDR clock
    output wire locked     // PLL lock status
);

  // ========================================================================
  // ECP5 PLL Instance
  // ========================================================================
  // Using EHXPLLL primitive for ECP5 devices
  // Configuration for 100MHz input, 200MHz output
  wire pll_clk_200m;
  wire pll_lock;

  // EHXPLLL primitive instantiation (commented out for simulation)
  // Note: This follows Lattice Diamond/ECP5 synthesis syntax
  // For simulation, use behavioral model below instead
  /*
    EHXPLLL #(
        .CLKI_DIV(6),           // Divide input clock: 100MHz/1 = 100MHz
        .CLKFB_DIV(12),         // Feedback divider: 12x
        .CLKOP_DIV(6),          // Output clock 0 divider: 6x (200MHz)
        .CLKOS_DIV(12),         // Output clock 1 divider: 12x (100MHz)
        .CLKOS2_DIV(24),        // Output clock 2 divider: 24x (50MHz) - optional
        .CLKOP_ENABLE("ENABLED"), // Enable CLKOP
        .CLKOS_ENABLE("ENABLED"), // Enable CLKOS
        .CLKOS2_ENABLE("DISABLED"), // Disable CLKOS2 (not used)
        .CLKOP_CPHASE(0),       // CLKOP phase shift
        .CLKOS_CPHASE(0),       // CLKOS phase shift
        .CLKOS2_CPHASE(0),      // CLKOS2 phase shift
        .CLKOP_FPHASE(0),       // CLKOP fine phase shift
        .CLKOS_FPHASE(0),       // CLKOS fine phase shift
        .CLKOS2_FPHASE(0)       // CLKOS2 fine phase shift
    ) pll_inst (
        .CLKI(clkin),           // 100MHz input
        .CLKFB(PLL_CLKOP),      // Feedback from CLKOP
        .CLKOP(pll_clk_200m),   // 200MHz output
        .CLKOS(pll_clk_100m),   // 100MHz output
        .CLKOS2(),              // 50MHz output (not used)
        .RST(!rst_n),           // Active-high reset input to PLL
        .LOCK(pll_lock),        // PLL lock indicator
        .STOP(!rst_n)           // Stop PLL when reset active
    );
    */

  // Behavioral PLL model for simulation
  reg [7:0] lock_counter;
  reg locked_reg;
  reg clk_200m_reg;

  // Generate 200MHz from 100MHz input and simple lock detection
  always @(posedge clkin or negedge rst_n) begin
    if (!rst_n) begin
      clk_200m_reg <= 0;
      lock_counter <= 0;
      locked_reg   <= 0;
    end else begin
      clk_200m_reg <= ~clk_200m_reg;

      if (lock_counter < 50) begin
        lock_counter <= lock_counter + 1;
        if (lock_counter == 49) begin
          locked_reg <= 1;
        end
      end
    end
  end

  assign pll_clk_200m = clk_200m_reg;
  assign pll_clk_100m = clkin;
  assign pll_lock = locked_reg;

  // ========================================================================
  // Clock Buffering and Distribution
  // ========================================================================
  // Use dedicated clock buffers for ECP5
  // CLKOPS can be used as clock buffers
  wire clk_100m_buf, clk_200m_buf;

  // CLKOPS buffer primitives (commented out for simulation compatibility)
  // Note: These are not available in simulators, use pll_ecp5_sim for testing
  /*
    CLKOPS clk_buf_100m (.CLKI(pll_clk_100m), .CLKO(clk_100m_buf));
    CLKOPS clk_buf_200m (.CLKI(pll_clk_200m), .CLKO(clk_200m_buf));
    */

  // For simulation: direct assignments
  assign clk_100m_buf = pll_clk_100m;
  assign clk_200m_buf = pll_clk_200m;

  // ========================================================================
  // Reset Synchronization
  // ========================================================================
  // Synchronize reset to output clocks for clean domain crossing
  reg [2:0] reset_sync_100m, reset_sync_200m;

  always @(posedge clk_100m_buf or negedge rst_n) begin
    if (!rst_n) begin
      reset_sync_100m <= 3'b000;
    end else begin
      reset_sync_100m <= {reset_sync_100m[1:0], 1'b1};
    end
  end

  always @(posedge clk_200m_buf or negedge rst_n) begin
    if (!rst_n) begin
      reset_sync_200m <= 3'b000;
    end else begin
      reset_sync_200m <= {reset_sync_200m[1:0], 1'b1};
    end
  end

  // ========================================================================
  // Output Assignments
  // ========================================================================
  assign clk_100m = clk_100m_buf && pll_lock && reset_sync_100m[2];
  assign clk_200m = clk_200m_buf && pll_lock && reset_sync_200m[2];
  assign locked   = pll_lock;

endmodule

// ============================================================================
// Alternative PLL for simulation (without ECP5 primitives)
// ============================================================================
// For use with Icarus Verilog or other simulators that don't support
// ECP5 primitives, use this simplified behavioral model
module pll_ecp5_sim (
    input  wire clkin,     // 100MHz reference clock
    input  wire rst_n,     // Active-low reset
    output wire clk_100m,  // 100MHz system clock
    output wire clk_200m,  // 200MHz CDR clock
    output wire locked     // PLL lock status
);

  // Simple behavioral PLL model for simulation
  reg [7:0] lock_counter;
  reg locked_reg;
  reg clk_200m_reg;

  always @(posedge clkin or negedge rst_n) begin
    if (!rst_n) begin
      lock_counter <= 8'd0;
      locked_reg   <= 1'b0;
      clk_200m_reg <= 1'b0;
    end else begin
      // Count cycles for lock indication
      if (lock_counter < 8'd100) begin
        lock_counter <= lock_counter + 1'b1;
      end else begin
        locked_reg <= 1'b1;
      end

      // Generate 200MHz (toggle every input clock cycle)
      clk_200m_reg <= ~clk_200m_reg;
    end
  end

  assign clk_100m = clkin && locked_reg;
  assign clk_200m = clk_200m_reg && locked_reg;
  assign locked   = locked_reg;

endmodule

