`timescale 1ns/1ps
`default_nettype none

module soc_top(
    input  wire                     clk,
    input  wire                   rst_n,

    output logic          hyperram_cs_n,
    output logic            hyperram_ck,
    output logic          hyperram_ck_n,
    output logic      hyperram_rwds_out,
    output logic       hyperram_rwds_oe,
    output logic[7:0]       hyperram_do,
    input  logic[7:0]       hyperram_di,
    output logic          hyperram_d_oe,
    output logic         hyperram_rst_n,

    output logic[3:0]          gpio_out,
    input logic[3:0]            gpio_in,
    output logic[3:0]           gpio_oe,

    output logic               spi_miso,
    input  logic               spi_mosi,
    input  logic                spi_sck,
    input  logic                 spi_cs,

    `ifdef VERILATOR
    output logic[7:0] spi_sim_tx,
    input  logic[7:0] spi_sim_rx,
    input  logic      spi_sim_transfer
    `endif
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

    logic       mnt_cmd_valid;
    logic       mnt_cmd_ready;
    logic[2:0]  mnt_cmd_index;
    logic       mnt_cmd_flush;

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
        .mem_dout_valid(mem_dout_valid),

        .mnt_cmd_valid(mnt_cmd_valid),
        .mnt_cmd_ready(mnt_cmd_ready),
        .mnt_cmd_index(mnt_cmd_index),
        .mnt_cmd_flush(mnt_cmd_flush)
    );

    //
    // External Memory Bus
    //
    logic[6:0]  mem_data_latency;
    logic       mem_as;

    mem_hyper mem(
        .clk(clk),
        .rst_n(rst_n),

        .data_latency(mem_data_latency),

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
        .cmd_as(mem_as),
        .cmd_address(mem_cmd_addr),
        
        .din(mem_din),
        .din_ready(mem_din_ready),

        .dout(mem_dout),
        .dout_valid(mem_dout_valid)
    );

    soc_perf perf(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(perf_cmd_valid),
        .cmd_ready(perf_cmd_ready),
        .cmd_wren(perf_cmd_wren),
        .cmd_address(perf_cmd_address),
        .cmd_data(perf_cmd_data),

        .rsp_valid(perf_rsp_valid),
        .rsp_data(perf_rsp_data),

        .mnt_cmd_valid(mnt_cmd_valid),
        .mnt_cmd_ready(mnt_cmd_ready),
        .mnt_cmd_index(mnt_cmd_index),
        .mnt_cmd_flush(mnt_cmd_flush),

        .mem_data_latency(mem_data_latency),
        .mem_as(mem_as),

        .gpio_out(gpio_out),
        .gpio_in(gpio_in),
        .gpio_oe(gpio_oe),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs),

        `ifdef VERILATOR
        .spi_sim_tx(spi_sim_tx),
        .spi_sim_rx(spi_sim_rx),
        .spi_sim_transfer(spi_sim_transfer)
        `endif
    );


endmodule