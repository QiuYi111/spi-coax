// ============================================================================
// Simulation-Compatible PLL Module for Testing
// ============================================================================
// This module provides clock generation for simulation environments
// where ECP5 primitives (EHXPLLL, CLKOPS) are not available
// ============================================================================

module pll_ecp5_sim (
    input  wire clkin,     // 100MHz reference clock
    input  wire rst_n,     // Active-low reset
    output wire clk_100m,  // 100MHz system clock
    output wire clk_200m,  // 200MHz CDR clock
    output wire locked     // PLL lock status
);

  // Simple clock generation for simulation
  reg clk_200m_reg = 0;
  reg clk_100m_reg = 0;
  reg locked_reg = 0;

  // Generate 200MHz from 100MHz input (divide by 2)
  always @(posedge clkin or negedge rst_n) begin
    if (!rst_n) begin
      clk_200m_reg <= 0;
    end else begin
      clk_200m_reg <= ~clk_200m_reg;
    end
  end

  // Pass through 100MHz
  always @(posedge clkin or negedge rst_n) begin
    if (!rst_n) begin
      clk_100m_reg <= 0;
    end else begin
      clk_100m_reg <= clkin;
    end
  end

  // Simple lock detection (lock after 5 cycles)
  reg [2:0] lock_counter = 0;
  always @(posedge clkin or negedge rst_n) begin
    if (!rst_n) begin
      lock_counter <= 0;
      locked_reg   <= 0;
    end else begin
      if (lock_counter < 5) begin
        lock_counter <= lock_counter + 1;
        if (lock_counter == 4) begin
          locked_reg <= 1;
        end
      end
    end
  end

  assign clk_100m = clk_100m_reg;
  assign clk_200m = clk_200m_reg;
  assign locked   = locked_reg;

endmodule

