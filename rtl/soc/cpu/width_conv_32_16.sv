// This module converts a 32 bit bus to a 16 bit bus for the CPU.
// As the memory on this system is 16 bit.

`timescale 1ns/1ps
`default_nettype none

module width_conv_32_16(
    input wire         clk,
    input wire         rst_n,

    input  logic       s_valid,
    output logic       s_ready,
    input  logic[31:0] s_addr,
    input  logic       s_wren,
    input  logic[31:0] s_write_data,
    input  logic[3:0]  s_write_mask,

    output logic       s_rsp_valid,
    output logic[31:0] s_rsp_data,


    output logic       d_valid,
    input  logic       d_ready,
    output logic[31:0] d_addr,
    output logic       d_wren,
    output logic[15:0] d_write_data,
    output logic[1:0]  d_write_mask,

    input  logic       d_rsp_valid,
    input  logic[15:0] d_rsp_data
);

    //
    // Generate Commands

    logic switch;

    logic[29:0] switch_addr;
    logic       swotch_wren;
    logic[15:0] switch_data;
    logic[1:0]  switch_mask;

    always_comb begin
        d_addr = switch ? {switch_addr, 2'b10} : {s_addr[31:2], 2'b00};
        d_wren = switch ? swotch_wren : s_wren;
        d_write_data = switch ? switch_data : s_write_data[15:0];
        d_write_mask = switch ? switch_mask : s_write_mask[1:0];

        d_valid = switch ? 1'b1 : s_valid;
        s_ready = switch ? 1'b0 : d_ready;
    end

    always_ff @(posedge clk) begin
        // Accept transfer
        if(switch && d_valid && d_ready) begin
            switch <= 1'b0;
        end else if(s_valid && s_ready) begin
            switch <= 1'b1;
            switch_addr <= s_addr[31:2];
            swotch_wren <= s_wren;
            switch_data <= s_write_data[31:16];
            switch_mask <= s_write_mask[3:2];
        end

        if(!rst_n) begin
            switch <= 1'b0;
        end
    end

    //
    // Generate Responses

    logic rsp_swtich;

    logic[15:0] rsp_switch_data;

    always_comb begin
        s_rsp_data = {d_rsp_data, rsp_switch_data};
        s_rsp_valid = rsp_swtich & d_rsp_valid;
    end

    always_ff @(posedge clk) begin
        if(d_rsp_valid) begin
            rsp_swtich <= !rsp_swtich;
            rsp_switch_data <= d_rsp_data;
        end

        if(!rst_n) begin
            rsp_swtich <= 1'b0;
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{s_addr[1:0]};

endmodule
