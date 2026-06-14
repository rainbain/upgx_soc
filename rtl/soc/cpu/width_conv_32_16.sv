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
    logic[31:0] switch_data;
    logic[3:0]  switch_mask;

    always_comb begin
        d_addr = {switch_addr, switch, 1'b0};
        d_write_data = switch ? switch_data[31:16] : switch_data[15:0];
        d_write_mask = switch ? switch_mask[3:2] : switch_mask[1:0];

        s_ready = !d_valid; // Idle or In Last State
    end

    always_ff @(posedge clk) begin
        // Accept a transfer
        if(s_ready && s_valid) begin
            switch_addr <= s_addr[31:2];
            switch_data <= s_write_data;
            switch_mask <= s_write_mask;
            d_wren <= s_wren;
            d_valid <= 1;
            switch <= 1'b0;
        end else if(!switch && d_valid && d_ready) begin
            // Next byte
            switch <= 1;
        end else if(switch && d_valid && d_ready) begin
            d_valid <= 1'b0;
        end

        if(!rst_n) begin
            d_valid <= 1'b0;
        end
    end

    //
    // Generate Responses

    logic rsp_switch;

    always_ff @(posedge clk) begin
        // First half
        if(rsp_switch == 0 && d_rsp_valid) begin
            rsp_switch <= 1;
            s_rsp_data[15:0] <= d_rsp_data;
        end

        // Second half
        s_rsp_valid <= 1'b0;
        if(rsp_switch == 1 && d_rsp_valid) begin
            rsp_switch <= 0;
            s_rsp_data[31:16] <= d_rsp_data;
            s_rsp_valid <= 1'b1;
        end

        if(!rst_n) begin
            rsp_switch <= 1'b0;
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{s_addr[1:0]};

endmodule
