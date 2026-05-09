// This module arbitrates together the CPU ICACHE and DCACHE into 1 bus
// This is to make a combined CPU load for the system arbiter.
// Simple priority base, data cache gets priority over instruction cache

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_arbiter(
    input wire         clk,
    input wire         rst_n,


    input  logic       i_valid,
    output logic       i_ready,
    input  logic       i_wren,
    input  logic[25:0] i_addr,

    output logic       i_din_ready,
    input  logic[15:0] i_din,

    output logic       i_dout_valid,
    output logic[15:0] i_dout,


    input  logic       d_valid,
    output logic       d_ready,
    input  logic       d_wren,
    input  logic[25:0] d_addr,

    output logic       d_din_ready,
    input  logic[15:0] d_din,

    output logic       d_dout_valid,
    output logic[15:0] d_dout,


    output logic       mem_valid,
    input  logic       mem_ready,
    output logic       mem_wren,
    output logic[25:0] mem_addr,

    input  logic       mem_din_ready,
    output logic[15:0] mem_din,

    input  logic       mem_dout_valid,
    input  logic[15:0] mem_dout
);
    logic i_active;
    logic d_active;

    logic[3:0] burst_counter;

    logic ready;
    always_comb begin
        ready = !(i_active || d_active);
        d_ready = ready;
        i_ready = ready && !d_valid;

        i_din_ready = mem_din_ready & i_active;
        d_din_ready = mem_din_ready & d_active;

        i_dout_valid = mem_dout_valid & i_active;
        d_dout_valid = mem_dout_valid & d_active;

        mem_din = i_active ? i_din : d_din;
        i_dout = mem_dout;
        d_dout = mem_dout;
    end

    always_ff @(posedge clk) begin
        // Accept Input
        if(d_ready && d_valid) begin
            mem_valid <= 1'b1;
            mem_wren <= d_wren;
            mem_addr <= d_addr;

            i_active <= 1'b0;
            d_active <= 1'b1;

            burst_counter <= 0;
        end else if(i_ready && i_valid) begin
            mem_valid <= 1'b1;
            mem_wren <= i_wren;
            mem_addr <= i_addr;

            i_active <= 1'b1;
            d_active <= 1'b0;

            burst_counter <= 0;
        end
        
        // Then  Accept Memory Transfer
        if(mem_valid && mem_ready) begin
            mem_valid <= 1'b0;
        end

        // Track burst progress and end once we get our 16 transfers
        if(mem_din_ready || mem_dout_valid) begin
            burst_counter <= burst_counter + 1;

            if(burst_counter == 15) begin
                i_active <= 1'b0;
                d_active <= 1'b0;
            end
        end

        if(!rst_n) begin
            mem_valid <= 1'b0;
            i_active <= 1'b0;
            d_active <= 1'b0;
        end
    end
endmodule
