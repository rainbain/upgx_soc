`timescale 1ns/1ps
`default_nettype none

module soc_top(
    input  wire        clk,
    input  wire        rst_n,

    output logic       hyperram_cs_n,
    output logic       hyperram_ck,
    output logic       hyperram_ck_n,
    output logic       hyperram_rwds_out,
    output logic       hyperram_rwds_oe,
    output logic[7:0]  hyperram_do,
    input  logic[7:0]  hyperram_di,
    output logic       hyperram_d_oe,
    output logic       hyperram_rst_n,

    output logic[3:0]  gpio_oe,
    input  logic[3:0]  gpio_in,
    output logic[3:0]  gpio_out,

    output logic       spi_miso,
    input  logic       spi_mosi,
    input  logic       spi_sck,
    input  logic       spi_cs
);
    // Main CPU
    //
    logic       mem_valid;
    logic       mem_ready;
    logic       mem_wren;
    logic[25:0] mem_addr;

    logic       mem_din_ready;
    logic[15:0] mem_din;

    logic       mem_dout_valid;
    logic[15:0] mem_dout;


    logic       perf_valid;
    logic       perf_ready;
    logic[15:0] perf_address;
    logic       perf_wren;
    logic[15:0] perf_write_data;

    logic       perf_rsp_valid;
    logic[15:0] perf_rsp_data;


    logic       mmio_valid;
    logic       mmio_ready;
    logic[7:0]  mmio_address;
    logic       mmio_wren;
    logic[15:0] mmio_write_data;

    logic       mmio_rsp_valid;
    logic[15:0] mmio_rsp_data;

    logic[6:0]  mem_data_latency;
    logic       mem_as;
    soc_cpu_top cpu(
        .clk(clk),
        .rst_n(rst_n),


        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),

        .mem_din_ready(mem_din_ready),
        .mem_din(mem_din),

        .mem_dout_valid(mem_dout_valid),
        .mem_dout(mem_dout),


        .perf_valid(perf_valid),
        .perf_ready(perf_ready),
        .perf_address(perf_address),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data),


        .mmio_valid(mmio_valid),
        .mmio_ready(mmio_ready),
        .mmio_address(mmio_address),
        .mmio_wren(mmio_wren),
        .mmio_write_data(mmio_write_data),

        .mmio_rsp_valid(mmio_rsp_valid),
        .mmio_rsp_data(mmio_rsp_data),


        .mem_data_latency(mem_data_latency),
        .mem_as(mem_as)
    );

    // HyperRAM Controller
    //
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

        .cmd_valid(mem_valid),
        .cmd_ready(mem_ready),
        .cmd_wren(mem_wren),
        .cmd_as(mem_as),
        .cmd_address(mem_addr),
        
        .din(mem_din),
        .din_ready(mem_din_ready),

        .dout(mem_dout),
        .dout_valid(mem_dout_valid)
    );

    // Perifierals
    //
    soc_perf perf(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(perf_valid),
        .perf_ready(perf_ready),
        .perf_address(perf_address),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data),


        .mmio_perf_valid(mmio_valid),
        .mmio_perf_ready(mmio_ready),
        .mmio_address(mmio_address),
        .mmio_wren(mmio_wren),
        .mmio_write_data(mmio_write_data),

        .mmio_rsp_valid(mmio_rsp_valid),
        .mmio_rsp_data(mmio_rsp_data),

        .gpio_oe(gpio_oe),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs)
    );


endmodule
