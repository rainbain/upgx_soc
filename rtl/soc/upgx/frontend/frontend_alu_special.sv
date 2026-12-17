`timescale 1ns/1ps
`default_nettype none

module frontend_alu_special(
    input wire        clk,

    input logic[31:0] input_value,

    output logic[31:0] output_value,

    input logic       cmd_minmax_valid,
    input logic       cmd_clear_enable
);
    logic[15:0] minmax_in;
    logic[15:0] minmax_min;
    logic[15:0] minmax_max;
    logic[31:0] mimax_value;
    always_comb begin
        minmax_in = input_value[31:16];
        mimax_value = {minmax_min, minmax_max};

        output_value = mimax_value;
    end

    always_ff @(posedge clk) begin
        if(cmd_minmax_valid) begin
            if(cmd_clear_enable) begin
                minmax_min <= minmax_in;
                minmax_max <= minmax_in;
            end else begin
                minmax_min <= minmax_in < minmax_min ? minmax_in : minmax_min;
                minmax_max <= minmax_in > minmax_max ? minmax_in : minmax_max;
            end
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{input_value[15:0]};
endmodule
