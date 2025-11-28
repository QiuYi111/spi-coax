// Verify Manchester encoding of problematic patterns
`timescale 1ns/1ps

module verify_manchester_encoding();

    reg [7:0] test_pattern;
    reg [15:0] manch_encoded;
    integer i;

    // Manchester encoding: 0->10, 1->01
    task encode_manchester;
        input [7:0] data_byte;
        output reg [15:0] manch_stream;
        integer i;
        begin
            manch_stream = 16'b0;
            for (i = 0; i < 8; i = i + 1) begin
                if (data_byte[7-i])  // MSB first
                    manch_stream[i*2 +: 2] = 2'b01;  // 1 -> 01
                else
                    manch_stream[i*2 +: 2] = 2'b10;  // 0 -> 10
            end
        end
    endtask

    initial begin
        $display("=== MANCHESTER ENCODING VERIFICATION ===");

        // Test 0x00
        test_pattern = 8'h00;
        encode_manchester(test_pattern, manch_encoded);
        $display("0x00 → Manchester: %016b", manch_encoded);
        display_transitions(manch_encoded, "0x00");

        // Test 0xFF
        test_pattern = 8'hFF;
        encode_manchester(test_pattern, manch_encoded);
        $display("0xFF → Manchester: %016b", manch_encoded);
        display_transitions(manch_encoded, "0xFF");

        // Test alternating patterns for comparison
        test_pattern = 8'h55;  // 01010101
        encode_manchester(test_pattern, manch_encoded);
        $display("0x55 → Manchester: %016b", manch_encoded);
        display_transitions(manch_encoded, "0x55");

        test_pattern = 8'hAA;  // 10101010
        encode_manchester(test_pattern, manch_encoded);
        $display("0xAA → Manchester: %016b", manch_encoded);
        display_transitions(manch_encoded, "0xAA");
    end

    task display_transitions;
        input [15:0] manch_data;
        input [31:0] pattern_name;
        integer i, transitions;
        begin
            transitions = 0;
            $display("  Transitions in %0s:", pattern_name);
            for (i = 0; i < 15; i = i + 1) begin
                if (manch_data[i] !== manch_data[i+1]) begin
                    transitions = transitions + 1;
                    $display("    Bit %0d→%0d: %0b→%0b", i, i+1, manch_data[i], manch_data[i+1]);
                end
            end
            // Check wraparound
            if (manch_data[15] !== manch_data[0]) begin
                transitions = transitions + 1;
                $display("    Bit 15→0: %0b→%0b (wraparound)", manch_data[15], manch_data[0]);
            end
            $display("  Total transitions: %0d", transitions);
        end
    endtask

endmodule