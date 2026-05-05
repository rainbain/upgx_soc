`timescale 1ns/1ps
`default_nettype none

module soc_memctl(
    input wire                clk,

    input  logic             valid,
    output logic             ready,
    input  logic              wren,
    input  logic[15:0]     address,
    input  logic[31:0]  write_data,
    output logic[31:0]   read_data,

    output logic       mnt_cmd_valid,
    input  logic       mnt_cmd_ready,
    output logic[2:0]  mnt_cmd_index,
    output logic       mnt_cmd_flush,

    output logic[6:0]  mem_data_latency,
    output logic       mem_as
);

    // Address decoder
    wire[1:0] reg_addr  = address[1:0];
    wire      REG_CACHE = reg_addr == 2'h0;
    wire      REG_HYPER = reg_addr == 2'h1;

    always_comb begin
        mnt_cmd_valid = valid & REG_CACHE;
        ready = mnt_cmd_valid ? mnt_cmd_ready : 1'b1;
        mnt_cmd_index = write_data[5:3];
        mnt_cmd_flush = write_data[31];

        read_data = {24'h0, mem_as, mem_data_latency};
    end

    always @ (posedge clk) begin
        if(valid & REG_HYPER & wren) begin
            mem_as <= write_data[7];
            mem_data_latency <= write_data[6:0];
        end
    end
endmodule