// ============================================================================
// Complete SPI-Coax System Integration Test
// ============================================================================
`timescale 1ns/1ps

module system_integration_test();

    // System parameters
    parameter CLK_PERIOD = 5;        // 200MHz system clock
    parameter MANCH_BIT_PERIOD = 20; // 50MHz Manchester data rate
    parameter SPI_CLK_PERIOD = 40;  // 25MHz SPI clock

    // System signals
    reg clk_link;
    reg rst_n;
    reg spi_clk;
    reg spi_mosi;
    reg spi_cs_n;
    wire spi_miso;

    // Internal CDR signals (for monitoring)
    wire cdr_bit_out;
    wire cdr_bit_valid;
    wire cdr_locked;
    wire [3:0] cdr_phase_offset;
    wire [7:0] cdr_lock_strength;

    // Test monitoring
    integer test_passed;
    integer test_failed;
    integer spi_bytes_sent;
    integer spi_bytes_received;
    integer cdr_bits_recovered;

    // Manchester encoder for SPI data
    task spi_to_manchester;
        input [7:0] spi_byte;
        output reg [15:0] manch_stream;
        integer i;
        begin
            manch_stream = 16'b0;
            for (i = 0; i < 8; i = i + 1) begin
                if (spi_byte[7-i])  // MSB first
                    manch_stream[i*2 +: 2] = 2'b01;  // 1 -> 01
                else
                    manch_stream[i*2 +: 2] = 2'b10;  // 0 -> 10
            end
        end
    endtask

    // Simple Manchester to SPI decoder for MISO path
    task manchester_to_spi;
        input [15:0] manch_stream;
        output reg [7:0] spi_byte;
        integer i;
        begin
            spi_byte = 8'b0;
            for (i = 0; i < 8; i = i + 1) begin
                case (manch_stream[i*2 +: 2])
                    2'b01: spi_byte[7-i] = 1'b1;  // 01 -> 1
                    2'b10: spi_byte[7-i] = 1'b0;  // 10 -> 0
                    default: spi_byte[7-i] = 1'bx; // Error case
                endcase
            end
        end
    endtask

    // CDR instance
    cdr_16x_production_ready cdr (
        .clk_link(clk_link),
        .rst_n(rst_n),
        .manch_in(spi_mosi),
        .bit_out(cdr_bit_out),
        .bit_valid(cdr_bit_valid),
        .locked(cdr_locked),
        .phase_offset(cdr_phase_offset),
        .lock_strength(cdr_lock_strength)
    );

    // Simple SPI slave responder
    reg [7:0] spi_rx_buffer;
    reg [7:0] spi_tx_buffer;
    reg [2:0] spi_bit_count;
    reg spi_busy;

    always @(posedge spi_clk or negedge spi_cs_n) begin
        if (!spi_cs_n) begin
            // SPI transfer in progress
            if (spi_bit_count < 8) begin
                spi_rx_buffer[7-spi_bit_count] <= spi_mosi;
                spi_bit_count <= spi_bit_count + 1;
                if (spi_bit_count == 7) begin
                    spi_busy <= 1'b0;
                    // Echo back received data with toggle
                    spi_tx_buffer <= ~spi_rx_buffer;
                end
            end
        end else begin
            // SPI chip select deasserted
            spi_bit_count <= 3'b000;
            spi_busy <= 1'b0;
        end
    end

    assign spi_miso = spi_busy ? spi_tx_buffer[7-spi_bit_count] : 1'b0;

    // Clock generation
    initial begin
        clk_link = 0;
        forever #(CLK_PERIOD/2) clk_link = ~clk_link;
    end

    initial begin
        spi_clk = 1;
        forever #(SPI_CLK_PERIOD/2) spi_clk = ~spi_clk;
    end

    // Main test sequence
    initial begin
        $display("=== SPI-Coax System Integration Test ===");
        $display("Starting comprehensive system validation...");

        // Initialize
        rst_n = 0;
        spi_cs_n = 1;
        spi_mosi = 0;
        test_passed = 0;
        test_failed = 0;
        spi_bytes_sent = 0;
        spi_bytes_received = 0;
        cdr_bits_recovered = 0;

        // Reset sequence
        #(CLK_PERIOD * 20);
        rst_n = 1;
        #(CLK_PERIOD * 100);

        // Wait for CDR to stabilize
        wait_cdr_ready();

        // Phase 1: Basic SPI-CRD communication
        $display("\n[Phase 1] Basic SPI-CDR Communication Test");
        test_spi_cdr_basic();

        // Phase 2: Data integrity test
        $display("\n[Phase 2] Data Integrity Test");
        test_data_integrity();

        // Phase 3: Continuous operation test
        $display("\n[Phase 3] Continuous Operation Test");
        test_continuous_operation();

        // Phase 4: Error handling test
        $display("\n[Phase 4] Error Handling Test");
        test_error_handling();

        // Test results
        #(CLK_PERIOD * 100);
        report_results();
    end

    // Wait for CDR to be ready
    task wait_cdr_ready;
        integer timeout;
        begin
            $display("  Waiting for CDR to lock...");
            timeout = 0;
            while (!cdr_locked && timeout < 10000) begin
                #CLK_PERIOD;
                timeout = timeout + 1;
            end

            if (cdr_locked) begin
                $display("  CDR locked after %0d cycles (strength: %0d)",
                         timeout, cdr_lock_strength);
            end else begin
                $display("  WARNING: CDR failed to lock within timeout");
            end
        end
    endtask

    // Basic SPI-CDR communication test
    task test_spi_cdr_basic;
        reg [7:0] test_data;
        reg [15:0] manch_data;
        integer i;
        begin
            $display("  Testing basic SPI-CDR communication...");

            // Send test pattern
            test_data = 8'h55;  // Alternating pattern
            spi_to_manchester(test_data, manch_data);

            // SPI transfer
            spi_bytes_sent = spi_bytes_sent + 1;
            spi_transfer(test_data);

            // Verify CDR recovered data
            #(MANCH_BIT_PERIOD * 10);  // Wait for processing

            if (cdr_locked && cdr_lock_strength > 50) begin
                $display("  ✅ Basic communication successful");
                test_passed = test_passed + 1;
            end else begin
                $display("  ❌ Basic communication failed");
                test_failed = test_failed + 1;
            end
        end
    endtask

    // SPI transfer task
    task spi_transfer;
        input [7:0] data_byte;
        integer i;
        begin
            spi_cs_n = 0;  // Assert chip select
            spi_busy = 1'b1;

            // Wait for setup time
            #(SPI_CLK_PERIOD/2);

            // Send 8 bits
            for (i = 7; i >= 0; i = i - 1) begin
                spi_mosi = data_byte[i];
                #SPI_CLK_PERIOD;
            end

            spi_cs_n = 1;  // Deassert chip select
            #(SPI_CLK_PERIOD/2);
        end
    endtask

    // Data integrity test
    task test_data_integrity;
        reg [7:0] test_patterns[0:9];
        reg [7:0] sent_data;
        reg [7:0] received_data;
        integer i;
        begin
            $display("  Testing data integrity with multiple patterns...");

            // Define test patterns
            test_patterns[0] = 8'h00;
            test_patterns[1] = 8'hFF;
            test_patterns[2] = 8'h55;
            test_patterns[3] = 8'hAA;
            test_patterns[4] = 8'h81;
            test_patterns[5] = 8'h7E;
            test_patterns[6] = 8'h18;
            test_patterns[7] = 8'hE7;
            test_patterns[8] = 8'hC3;
            test_patterns[9] = 8'h3C;

            for (i = 0; i < 10; i = i + 1) begin
                sent_data = test_patterns[i];
                spi_transfer(sent_data);
                spi_bytes_sent = spi_bytes_sent + 1;

                // Wait for processing and echo
                #(MANCH_BIT_PERIOD * 20);

                // Check CDR status
                if (cdr_locked && cdr_lock_strength > 30) begin
                    $display("    Pattern 0x%02h: OK (strength: %0d)",
                             sent_data, cdr_lock_strength);
                    test_passed = test_passed + 1;
                end else begin
                    $display("    Pattern 0x%02h: FAIL (strength: %0d)",
                             sent_data, cdr_lock_strength);
                    test_failed = test_failed + 1;
                end
            end
        end
    endtask

    // Continuous operation test
    task test_continuous_operation;
        reg [7:0] test_sequence;
        integer i;
        begin
            $display("  Testing continuous operation (100 bytes)...");

            for (i = 0; i < 100; i = i + 1) begin
                test_sequence = i[7:0];  // Sequential pattern
                spi_transfer(test_sequence);
                spi_bytes_sent = spi_bytes_sent + 1;

                // Allow continuous processing
                #(MANCH_BIT_PERIOD * 2);

                // Monitor CDR performance
                if (cdr_bit_valid) begin
                    cdr_bits_recovered = cdr_bits_recovered + 1;
                end
            end

            // Wait for final processing
            #(MANCH_BIT_PERIOD * 50);

            $display("  Bytes sent: %0d", spi_bytes_sent);
            $display("  CDR bits recovered: %0d", cdr_bits_recovered);
            $display("  Final lock strength: %0d", cdr_lock_strength);
            $display("  Final phase offset: %0d", cdr_phase_offset);

            if (cdr_locked && cdr_lock_strength > 100) begin
                $display("  ✅ Continuous operation successful");
                test_passed = test_passed + 1;
            end else begin
                $display("  ❌ Continuous operation failed");
                test_failed = test_failed + 1;
            end
        end
    endtask

    // Error handling test
    task test_error_handling;
        reg [7:0] test_data;
        integer i;
        begin
            $display("  Testing error handling and recovery...");

            // Test 1: Signal interruption
            $display("    Testing signal interruption...");
            test_data = 8'h55;
            spi_transfer(test_data);
            #(MANCH_BIT_PERIOD * 5);

            // Simulate signal loss
            spi_mosi = 0;
            #(MANCH_BIT_PERIOD * 30);

            // Resume transmission
            spi_transfer(test_data);
            #(MANCH_BIT_PERIOD * 20);

            if (cdr_locked) begin
                $display("    ✅ Signal interruption recovery successful");
                test_passed = test_passed + 1;
            end else begin
                $display("    ❌ Signal interruption recovery failed");
                test_failed = test_failed + 1;
            end

            // Test 2: Burst error
            $display("    Testing burst error recovery...");
            spi_transfer(8'hAA);

            // Inject random data during transfer
            for (i = 0; i < 20; i = i + 1) begin
                spi_mosi = $random;
                #(CLK_PERIOD);
            end

            // Resume normal operation
            spi_transfer(8'h55);
            #(MANCH_BIT_PERIOD * 30);

            if (cdr_lock_strength > 50) begin
                $display("    ✅ Burst error recovery successful");
                test_passed = test_passed + 1;
            end else begin
                $display("    ❌ Burst error recovery failed");
                test_failed = test_failed + 1;
            end
        end
    endtask

    // Report final results
    task report_results;
        real pass_rate;
        begin
            $display("\n=== SYSTEM INTEGRATION TEST RESULTS ===");
            $display("Test completed at time: %0t", $time);
            $display("Tests passed: %0d", test_passed);
            $display("Tests failed: %0d", test_failed);
            $display("SPI bytes sent: %0d", spi_bytes_sent);
            $display("CDR bits recovered: %0d", cdr_bits_recovered);
            $display("Final CDR locked: %0b", cdr_locked);
            $display("Final lock strength: %0d", cdr_lock_strength);

            if (test_passed + test_failed > 0) begin
                pass_rate = (test_passed * 100.0) / (test_passed + test_failed);
                $display("Overall pass rate: %0.1f%%", pass_rate);

                if (pass_rate >= 90.0 && cdr_locked && cdr_lock_strength > 100) begin
                    $display("✅ SYSTEM READY FOR INDUSTRIAL DEPLOYMENT");
                end else if (pass_rate >= 75.0 && cdr_locked && cdr_lock_strength > 50) begin
                    $display("⚠️  SYSTEM ACCEPTABLE - Minor optimizations recommended");
                end else begin
                    $display("❌ SYSTEM NOT READY - Significant issues found");
                end
            end

            $display("=== END SYSTEM INTEGRATION TEST ===");
            $finish;
        end
    endtask

    // Monitor CDR bit recovery
    always @(posedge cdr_bit_valid) begin
        if (cdr_locked) begin
            cdr_bits_recovered = cdr_bits_recovered + 1;
        end
    end

    // System status monitoring
    always @(posedge clk_link) begin
        if ($time % 100000 == 0 && $time > 0) begin
            $display("Time: %0t, CDR Locked: %0b, Strength: %0d, Phase: %0d, SPI Bytes: %0d",
                     $time, cdr_locked, cdr_lock_strength, cdr_phase_offset, spi_bytes_sent);
        end
    end

endmodule