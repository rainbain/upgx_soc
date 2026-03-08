`timescale 1ns/1ps
`default_nettype none

module soc_top(
    input  wire          clk,
    input  wire        rst_n,

    output  wire     spi_miso,
    input wire     spi_mosi,
    input wire      spi_sck,
    input wire        spi_cs,

    input wire[3:0] gpio_in,
    output wire[3:0] gpio_out,
    output wire[3:0] gpio_oe,

    output logic      hyperram_cs_n,
    output logic      hyperram_ck,
    output logic      hyperram_ck_n,
    output logic      hyperram_rwds_out,
    output logic      hyperram_rwds_oe,
    output logic[7:0] hyperram_do,
    input  logic[7:0] hyperram_di,
    output logic      hyperram_d_oe,
    output logic      hyperram_rst_n
);
    //
    // Main CPU
    //

    logic         perf_cmd_valid;
    logic         perf_cmd_ready;
    logic          perf_cmd_wren;
    logic[28:0] perf_cmd_address;
    logic[31:0]    perf_cmd_data;
    
    logic          perf_rsp_valid;
    logic[31:0]     perf_rsp_data;


    logic          mem_cmd_valid;
    logic          mem_cmd_ready;
    logic           mem_cmd_wren;
    logic[25:0]     mem_cmd_addr;

    logic[15:0]          mem_din;
    logic          mem_din_ready;

    logic[15:0]         mem_dout;
    logic         mem_dout_valid;

    soc_cpu cpu(
        .clk(clk),
        .rst_n(rst_n),

        .perf_cmd_valid(perf_cmd_valid),
        .perf_cmd_ready(perf_cmd_ready),
        .perf_cmd_wren(perf_cmd_wren),
        .perf_cmd_address(perf_cmd_address),
        .perf_cmd_data(perf_cmd_data),

        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data),

        .mem_cmd_valid(mem_cmd_valid),
        .mem_cmd_ready(mem_cmd_ready),
        .mem_cmd_wren(mem_cmd_wren),
        .mem_cmd_addr(mem_cmd_addr),

        .mem_din(mem_din),
        .mem_din_ready(mem_din_ready),

        .mem_dout(mem_dout),
        .mem_dout_valid(mem_dout_valid)
    );

    //
    // External Memory Bus
    //
    mem_hyper mem(
        .clk(clk),
        .rst_n(rst_n),

        .data_latency(7'b12),

        .hyperram_cs_n(hyperram_cs_n),
        .hyperram_ck(hyperram_ck),
        .hyperram_ck_n(hyperram_ck_n),
        .hyperram_rwds_out(hyperram_rwds_out),
        .hyperram_rwds_oe(hyperram_rwds_oe),
        .hyperram_do(hyperram_do),
        .hyperram_di(hyperram_di),
        .hyperram_d_oe(hyperram_d_oe),
        .hyperram_rst_n(hyperram_rst_n),

        .cmd_valid(mem_cmd_valid),
        .cmd_ready(mem_cmd_ready),
        .cmd_wren(mem_cmd_wren),
        .cmd_as(1'b0),
        .cmd_address(mem_cmd_addr),
        
        .din(mem_din),
        .din_ready(mem_din_ready),

        .dout(mem_dout),
        .dout_valid(mem_dout_valid)
    );




endmodule