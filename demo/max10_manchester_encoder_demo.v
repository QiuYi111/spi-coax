// ============================================================================
// Manchester Encoder - MAX10 Demo Version (Fixed Data Test)
// ============================================================================
// Based on manchester_encoder_100m.v with following modifications:
// - Lower clock frequency for Arduino compatibility (1MHz instead of 100MHz)
// - Fixed test data generation instead of SPI input
// - Simple single-ended output (no differential)
// - Integrated test data generator
//
// Encoding scheme: 4 clock cycles per bit (same as original)
//   - Bit rate: 250 kbps (data) → 500 kbps Manchester line rate
//   - Clock period: 1us @ 1MHz (Arduino-friendly)
//   - Bit period: 4us (4 clock cycles)
//   - Encoding: bit=0 -> 0→1 transition, bit=1 -> 1→0 transition
// ============================================================================

module manchester_encoder_demo (
    input wire clk_1m,       // 1MHz clock (divide down from 50MHz)
    input wire rst_n,         // Reset (active low)
    input wire start_test,    // Start test transmission

    // Single-ended Manchester output
    output wire manch_out,    // Manchester encoded data
    output wire tx_active,    // Transmission active indicator
    output wire [2:0] test_id // Test pattern ID (for debugging)
);

  // ========================================================================
  // Test Data Generator
  // ========================================================================
  // Test patterns: 8 different patterns for comprehensive testing
  reg [7:0] test_patterns [0:7];
  reg [2:0] current_pattern;
  reg [7:0] current_byte;
  reg [2:0] bit_count;
  reg       test_active;

  // Initialize test patterns (known good patterns)
  initial begin
    test_patterns[0] = 8'h55;  // 01010101 - Alternating pattern
    test_patterns[1] = 8'hAA;  // 10101010 - Inverted alternating
    test_patterns[2] = 8'hFF;  // 11111111 - All ones
    test_patterns[3] = 8'h00;  // 00000000 - All zeros
    test_patterns[4] = 8'h5A;  // 01011010 - Mixed pattern
    test_patterns[5] = 8'hA5;  // 10100101 - Inverted mixed
    test_patterns[6] = 8'h96;  // 10010110 - Complex pattern
    test_patterns[7] = 8'h69;  // 01101001 - Inverted complex
  end

  // Test control state machine
  reg [1:0] test_state;
  localparam STATE_IDLE = 2'b00;
  localparam STATE_BYTE = 2'b01;
  localparam STATE_NEXT = 2'b10;
  localparam STATE_DONE = 2'b11;

  always @(posedge clk_1m or negedge rst_n) begin
    if (!rst_n) begin
      test_state <= STATE_IDLE;
      current_pattern <= 3'b000;
      current_byte <= 8'h00;
      bit_count <= 3'b000;
      test_active <= 1'b0;
    end else begin
      case (test_state)
        STATE_IDLE: begin
          test_active <= 1'b0;
          if (start_test) begin
            test_state <= STATE_BYTE;
            current_pattern <= 3'b000;
            current_byte <= test_patterns[0];
            bit_count <= 3'b000;
            test_active <= 1'b1;
          end
        end

        STATE_BYTE: begin
          if (bit_count == 3'b111) begin //如果有 8 位，就进入下一个状态
            test_state <= STATE_NEXT;
          end
          bit_count <= bit_count + 1'b1;
        end

        STATE_NEXT: begin
          if (current_pattern == 3'b111) begin
            test_state <= STATE_DONE;
          end else begin
            current_pattern <= current_pattern + 1'b1;
            current_byte <= test_patterns[current_pattern + 1'b1];
            bit_count <= 3'b000;
            test_state <= STATE_BYTE;
          end
        end

        STATE_DONE: begin
          test_active <= 1'b0;
          if (!start_test) begin
            test_state <= STATE_IDLE;
          end
        end

        default: test_state <= STATE_IDLE;
      endcase
    end
  end

  // ========================================================================
  // Manchester Encoder Core (identical to original logic)
  // ========================================================================
  reg [1:0] half_cnt;
  reg       bit_reg;
  reg       last_bit_valid;

  // Serial bit extraction from current byte
  wire current_bit = current_byte[7-bit_count];

  always @(posedge clk_1m or negedge rst_n) begin
    if (!rst_n) begin
      half_cnt <= 2'b00;
      bit_reg <= 1'b0;
      last_bit_valid <= 1'b0;
    end else if (test_active && test_state == STATE_BYTE) begin
      if (half_cnt == 2'b00) begin
        // Start of new bit
        half_cnt <= 2'b01;
        bit_reg <= current_bit;
        last_bit_valid <= 1'b1;
      end else if (half_cnt != 2'b11) begin
        // Continue counting
        half_cnt <= half_cnt + 1'b1;
        last_bit_valid <= 1'b0;
      end else begin
        // End of bit
        half_cnt <= 2'b00;
        last_bit_valid <= 1'b0;
      end
    end else begin
      // No transmission
      half_cnt <= 2'b00;
      last_bit_valid <= 1'b0;
    end
  end

  // ========================================================================
  // Output Generation (same logic as original)
  // ========================================================================
  wire first_half = (half_cnt < 2'b10);

  assign manch_out = test_active ? (first_half ? bit_reg : ~bit_reg) : 1'b0;
  assign tx_active = test_active;
  assign test_id = current_pattern;

endmodule

// ============================================================================
// Top-Level Demo Module - 12MHz Version
// ============================================================================
module demo_top (
    input wire clk_12m,      // 12MHz input clock (modified for 12MHz MAX10)
    input wire rst_n,        // Reset button (active low)
    input wire start_btn,    // Start test button

    output wire manch_out,   // Manchester output to Arduino
    output wire led_tx,      // TX active LED
    output wire [2:0] led_pattern  // Pattern ID LEDs
);

  // Clock divider: 12MHz → 1.5MHz (optimal for Arduino compatibility)
  reg [3:0] clk_div;
  wire clk_1_5m = clk_div[2];  // 12MHz/8 = 1.5MHz

  // Alternative: Use slower 1MHz if needed for better reliability
  // wire clk_1m = clk_div[3];   // 12MHz/12 = 1MHz

  always @(posedge clk_12m or negedge rst_n) begin
    if (!rst_n) begin
      clk_div <= 4'b0000;
    end else begin
      clk_div <= clk_div + 1'b1;
    end
  end

  // Manchester encoder instance
  manchester_encoder_demo encoder (
    .clk_1m(clk_1_5m),    // Use 1.5MHz clock for PoC
    .rst_n(rst_n),
    .start_test(start_btn),
    .manch_out(manch_out),
    .tx_active(led_tx),
    .test_id(led_pattern)
  );

endmodule