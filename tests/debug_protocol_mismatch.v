// Debug: Protocol Mismatch Analysis
`timescale 1ns/1ps

module debug_protocol_mismatch();

    // System parameters
    parameter CLK_PERIOD = 5;        // 200MHz CDR clock
    parameter SPI_CLK_PERIOD = 40;  // 25MHz SPI clock
    parameter MANCH_BIT_PERIOD = 20; // 50Mbps Manchester

    // Test signals
    reg clk_link;
    reg rst_n;
    reg spi_clk;
    reg spi_mosi;
    reg spi_cs_n;

    // Manchester encoding signals (what CDR expects)
    reg manch_encoded_bit;

    // CDR outputs
    wire bit_out;
    wire bit_valid;
    wire locked;
    wire [7:0] lock_strength;
    wire [3:0] phase_offset;

    // Test monitoring
    integer transition_count;
    integer stable_count;

    // CDR instance
    cdr_16x_production_ready cdr (
        .clk_link(clk_link),
        .rst_n(rst_n),
        .manch_in(spi_mosi),  // Direct SPI connection (PROBLEM)
        .bit_out(bit_out),
        .bit_valid(bit_valid),
        .locked(locked),
        .phase_offset(phase_offset),
        .lock_strength(lock_strength)
    );

    // Clock generation
    initial begin
        clk_link = 0;
        forever #(CLK_PERIOD/2) clk_link = ~clk_link;
    end

    initial begin
        spi_clk = 1;
        forever #(SPI_CLK_PERIOD/2) spi_clk = ~spi_clk;
    end

    // Test to demonstrate protocol mismatch
    initial begin
        $display("=== PROTOCOL MISMATCH DEBUG ANALYSIS ===");
        $display("Testing: SPI data vs Manchester encoding expectations");

        // Initialize
        rst_n = 0;
        spi_cs_n = 1;
        spi_mosi = 0;
        transition_count = 0;
        stable_count = 0;

        #(CLK_PERIOD * 20);
        rst_n = 1;
        #(CLK_PERIOD * 50);

        // Test 1: Send SPI data pattern 0x55 (alternating bits)
        $display("\n[Test 1] Sending SPI pattern 0x55 (01010101)");
        send_spi_byte(8'h55);
        #(CLK_PERIOD * 100);

        // Test 2: Send proper Manchester encoded pattern
        $display("\n[Test 2] Sending Manchester encoded pattern");
        send_manchester_pattern();
        #(CLK_PERIOD * 100);

        // Analysis
        analyze_results();
        $finish;
    end

    // Send SPI byte (current flawed method)
    task send_spi_byte;
        input [7:0] data;
        integer i;
        begin
            spi_cs_n = 0;
            $display("  SPI sending 0x%02h", data);

            for (i = 7; i >= 0; i = i - 1) begin
                spi_mosi = data[i];
                #SPI_CLK_PERIOD;
                $display("    Bit %0d: %0b (value stays for %0dns)",
                         7-i, data[i], SPI_CLK_PERIOD);
            end

            spi_cs_n = 1;
            #(SPI_CLK_PERIOD);
        end
    endtask

    // Send Manchester encoded pattern (what CDR actually needs)
    task send_manchester_pattern;
        integer i, j;
        begin
            $display("  Manchester sending alternating pattern (01 10 01 10...)");

            // Send multiple Manchester bits
            for (i = 0; i < 8; i = i + 1) begin
                for (j = 0; j < 2; j = j + 1) begin
                    case (j)
                        0: spi_mosi = 1'b0;  // First half
                        1: spi_mosi = 1'b1;  // Second half for '1'
                    endcase

                    #(MANCH_BIT_PERIOD/2);  // 10ns per half-bit
                    $display("    Manchester half-bit %0d: %0b (5ns duration)",
                             i*2+j, spi_mosi);
                end
            end
        end
    endtask

    // Monitor signal transitions
    reg prev_mosi;
    always @(posedge clk_link) begin
        if (spi_mosi !== prev_mosi) begin
            transition_count = transition_count + 1;
            $display("Time %0t: SPI_MOSI transition %0b→%0b (total: %0d)",
                     $time, prev_mosi, spi_mosi, transition_count);
        end else begin
            stable_count = stable_count + 1;
        end
        prev_mosi = spi_mosi;
    end

    // Analysis results
    task analyze_results;
        real expected_transitions, actual_transitions;
        begin
            $display("\n=== ANALYSIS RESULTS ===");
            $display("Total CDR clock cycles observed: %0d", stable_count);
            $display("Total signal transitions: %0d", transition_count);
            $display("Final CDR locked: %0b", locked);
            $display("Final lock strength: %0d", lock_strength);

            // Calculate transition density
            expected_transitions = stable_count / 4.0;  // Manchester should have transition every 4 clocks
            actual_transitions = transition_count;

            $display("Expected transitions (Manchester): %0.1f", expected_transitions);
            $display("Actual transitions (SPI): %0.0f", actual_transitions);

            if (actual_transitions < expected_transitions / 2) begin
                $display("❌ CRITICAL: Insufficient transitions for CDR locking!");
                $display("   Manchester requires transitions every 4 cycles (50ns)");
                $display("   SPI provides transitions every 40ns (25MHz SPI clock)");
                $display("   CDR expects 200MHz sampling of 50Mbps data");
                $display("");
                $display("🔍 ROOT CAUSE: Protocol and clock rate mismatch!");
                $display("   - CDR expects: 50Mbps Manchester (10ns bit period)");
                $display("   - SPI provides: 25MHz data (40ns bit period)");
                $display("   - Clock mismatch: 4x slower than expected");
            end else if (locked && lock_strength > 50) begin
                $display("✅ CDR locking successful");
            end else begin
                $display("⚠️  CDR locking weak - investigate further");
            end
        end
    endtask

    // Monitor CDR status
    always @(posedge clk_link) begin
        if ($time % 50000 == 0 && $time > 0) begin
            $display("Time %0t: CDR Locked=%0b, Strength=%0d, Phase=%0d",
                     $time, locked, lock_strength, phase_offset);
        end
    end

endmodule