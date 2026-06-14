`timescale 1ns/1ps
`default_nettype none

// This is a simple registr page with
// two sections, 1 read port, 1 write port

module frontend_reg(
    input wire         clk,

    input  logic       dsp_valid,
    input  logic[1:0]  dsp_a_select, // X, Y, Z, W
    output logic[15:0] dsp_a,
    input  logic[1:0]  dsp_b_select, // G0, G1, G2, G3
    output logic[31:0] dsp_b,

    input  logic       ls_valid,
    input  logic       ls_wren,
    input  logic[2:0]  ls_select, // XY, ZW, XY, ZW, G0, G1, G2, G3
    input  logic[31:0] ls_write_data
);
    reg[31:0] vector_page[0:1];
    reg[31:0] matrix_page[0:3];

    //
    // DSP vector read mux
    logic[31:0] vector_mux;
    always_comb begin
        vector_mux = vector_page[dsp_a_select[1]];
    end

    //
    // Read Write Logic
    always_ff @(posedge clk) begin
        if(ls_valid && ls_wren) begin
            if(ls_select[2]) begin
                matrix_page[ls_select[1:0]] <= ls_write_data;
            end else begin
                vector_page[ls_select[0]] <= ls_write_data;
            end
        end

        if(dsp_valid) begin
            dsp_a <= dsp_a_select[0] ? vector_mux[31:16] : vector_mux[15:0];
            dsp_b <= matrix_page[dsp_b_select];
        end
    end

endmodule
