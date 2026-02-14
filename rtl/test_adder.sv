module test_adder(
    input wire clk,
    input wire rst_n,
    input wire enable,

    input wire[7:0] a,
    input wire[7:0] b,

    output reg[7:0] c
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            c <= 3;
        end else begin
            if(enable) begin
                c <= a + b;
            end
        end
    end
endmodule