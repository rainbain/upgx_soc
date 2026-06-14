`timescale 1ns/1ps
`default_nettype none

module frontend_memory(
    input wire         clk,

    input logic        ls_valid,
    input logic[7:0]   ls_address,
    input logic       ls_wren,
    input logic[31:0]  ls_write_data,
    output logic[31:0] ls_read_data,

    input  logic       debug_mem_valid,
    input  logic[7:0]  debug_mem_addr,
    input  logic       debug_mem_wren,
    input  logic[31:0] debug_mem_write_data,
    output logic[31:0] debug_mem_read_data
);
    reg[31:0] bram[0:255];

    initial begin
        $readmemh("build/frontend_memory.mem", bram); 
    end

    always_ff @ (posedge clk) begin
        if(ls_valid) begin
            if(ls_wren) begin
                bram[ls_address] <= ls_write_data;
            end else begin
                ls_read_data <= bram[ls_address];
            end
        end else if(debug_mem_valid) begin
            if(debug_mem_wren) begin
                bram[debug_mem_addr] <= debug_mem_write_data;
            end else begin
                debug_mem_read_data <= bram[debug_mem_addr];
            end
        end
    end

endmodule
