// This module is the top level logic for the System CPU
// It contains the CPU, cachce, bus arbiters, and periferal bus.

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_top(
    input wire         clk,
    input wire         rst_n,

    output logic       mem_valid,
    input  logic       mem_ready,
    output logic       mem_wren,
    output logic[25:0] mem_addr,

    input  logic       mem_din_ready,
    output logic[15:0] mem_din,

    input  logic       mem_dout_valid,
    input  logic[15:0] mem_dout
);
    //
    // Main CPU Core

    logic       core_i_valid;
    logic       core_i_ready;
    logic[31:0] core_i_addr;
    logic       core_i_rsp_valid;
    logic[31:0] core_i_rsp_data;

    logic       core_d_valid;
    logic       core_d_ready;
    logic       core_d_wren;
    logic[3:0]  core_d_mask;
    logic[31:0] core_d_addr;
    logic[31:0] core_d_write_data;
    logic[1:0]  core_d_wirte_data_size;
    logic       core_d_rsp_ready;
    logic[31:0] core_d_rsp_data;

    VexRiscv core(
        .iBus_cmd_valid(core_i_valid),
        .iBus_cmd_ready(core_i_ready),
        .iBus_cmd_payload_pc(core_i_addr),
        .iBus_rsp_valid(core_i_rsp_valid),
        .iBus_rsp_payload_error(0),
        .iBus_rsp_payload_inst(core_i_rsp_data),

        .timerInterrupt(0),
        .externalInterrupt(0),
        .softwareInterrupt(0),

        .dBus_cmd_valid(core_d_valid),
        .dBus_cmd_ready(core_d_ready),
        .dBus_cmd_payload_wr(core_d_wren),
        .dBus_cmd_payload_mask(core_d_mask),
        .dBus_cmd_payload_address(core_d_addr),
        .dBus_cmd_payload_data(core_d_write_data),
        .dBus_cmd_payload_size(core_d_wirte_data_size),
        .dBus_rsp_ready(core_d_rsp_ready),
        .dBus_rsp_error(0),
        .dBus_rsp_data(core_d_rsp_data),

        .clk(clk),
        .reset(!rst_n)
    );

    //
    // 16 to 32 bit bus converters
    logic       i16_valid;
    logic       i16_ready;
    logic[31:0] i16_addr;
    logic       i16_wren;
    logic[15:0] i16_write_data;
    logic[15:0] i16_write_mask;
    logic       i16_rsp_valid;
    logic[15:0] i16_rsp_data;

    logic       d16_valid;
    logic       d16_ready;
    logic[31:0] d16_addr;
    logic       d16_wren;
    logic[15:0] d16_write_data;
    logic[15:0] d16_write_mask;
    logic       d16_rsp_valid;
    logic[15:0] d16_rsp_data;
    
    width_conv_32_16 iconv(
        .clk(clk),
        .rst_n(rst_n),

        .s_valid(core_i_valid),
        .s_ready(core_i_ready),
        .s_addr(core_i_addr),
        .s_wren(0),
        .s_write_data(0),
        .s_write_mask(0),
        .s_rsp_valid(core_i_rsp_valid),
        .s_rsp_data(core_i_rsp_data),

        .d_valid(i16_valid),
        .d_ready(i16_ready),
        .d_addr(i16_addr),
        .d_wren(i16_wren),
        .d_write_data(i16_write_data),
        .d_write_mask(i16_write_mask),
        .d_rsp_valid(i16_rsp_valid),
        .d_rsp_data(i16_rsp_data)
    );

    width_conv_32_16 dconv(
        .clk(clk),
        .rst_n(rst_n),

        .s_valid(core_d_valid),
        .s_ready(core_d_ready),
        .s_addr(core_d_addr),
        .s_wren(core_d_wren),
        .s_write_data(core_d_write_data),
        .s_write_mask(core_d_mask),
        .s_rsp_valid(core_d_rsp_ready),
        .s_rsp_data(core_d_rsp_data),

        .d_valid(d16_valid),
        .d_ready(d16_ready),
        .d_addr(d16_addr),
        .d_wren(d16_wren),
        .d_write_data(d16_write_data),
        .d_write_mask(d16_write_mask),
        .d_rsp_valid(d16_rsp_valid),
        .d_rsp_data(d16_rsp_data)
    );

    //
    // CPU CACHE
    logic       icache_valid;
    logic       icache_ready;
    logic       icache_wren;
    logic[25:0] icache_addr;
    logic       icache_din_ready;
    logic[15:0] icache_din;
    logic       icache_dout_valid;
    logic[15:0] icache_dout;

    logic       dcache_valid;
    logic       dcache_ready;
    logic       dcache_wren;
    logic[25:0] dcache_addr;
    logic       dcache_din_ready;
    logic[15:0] dcache_din;
    logic       dcache_dout_valid;
    logic[15:0] dcache_dout;

    soc_cpu_cache icache(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(i16_valid),
        .cmd_ready(i16_ready),
        .cmd_address(i16_addr),
        .cmd_wren(i16_wren),
        .cmd_write_data(i16_write_data),
        .cmd_write_mask(i16_write_mask),

        .rsp_valid(i16_rsp_valid),
        .rsp_data(i16_rsp_data),

        .mem_valid(icache_valid),
        .mem_ready(icache_ready),
        .mem_wren(icache_wren),
        .mem_addr(icache_addr),

        .mem_din_ready(icache_din_ready),
        .mem_din(icache_din),

        .mem_dout_valid(icache_dout_valid),
        .mem_dout(icache_dout)
    );

    soc_cpu_cache dcache(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(d16_valid),
        .cmd_ready(d16_ready),
        .cmd_address(d16_addr),
        .cmd_wren(d16_wren),
        .cmd_write_data(d16_write_data),
        .cmd_write_mask(d16_write_mask),

        .rsp_valid(d16_rsp_valid),
        .rsp_data(d16_rsp_data),

        .mem_valid(dcache_valid),
        .mem_ready(dcache_ready),
        .mem_wren(dcache_wren),
        .mem_addr(dcache_addr),

        .mem_din_ready(dcache_din_ready),
        .mem_din(dcache_din),

        .mem_dout_valid(dcache_dout_valid),
        .mem_dout(dcache_dout)
    );

    //
    // BUS ARBITER
    // ICACHE | DCACHE -> MEM
    soc_cpu_arbiter arbiter(
        .clk(clk),
        .rst_n(rst_n),

        .i_valid(icache_valid),
        .i_ready(icache_ready),
        .i_wren(icache_wren),
        .i_addr(icache_addr),

        .i_din_ready(icache_din_ready),
        .i_din(icache_din),

        .i_dout_valid(icache_dout_valid),
        .i_dout(icache_dout),


        .d_valid(dcache_valid),
        .d_ready(dcache_ready),
        .d_wren(dcache_wren),
        .d_addr(dcache_addr),

        .d_din_ready(dcache_din_ready),
        .d_din(dcache_din),

        .d_dout_valid(dcache_dout_valid),
        .d_dout(dcache_dout),


        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),

        .mem_din_ready(mem_din_ready),
        .mem_din(mem_din),

        .mem_dout_valid(mem_dout_valid),
        .mem_dout(mem_dout)
    );
endmodule