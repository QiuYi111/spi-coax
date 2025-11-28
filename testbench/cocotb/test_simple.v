// Simple test module for CocoTB
module test_simple (
    input clk,
    input rst_n,
    output reg [7:0] counter
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        counter <= 8'h0;
    else
        counter <= counter + 1;
end

endmodule
