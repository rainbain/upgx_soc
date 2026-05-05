`timescale 1ns/1ps
`default_nettype none

module top_level_sim (
    input wire clk,
    input wire rst_n,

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
    input  logic[3:0]           gpio_in,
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
    soc_top soc_top(
        .clk(clk),
        .rst_n(rst_n),

        .hyperram_cs_n(hyperram_cs_n),
        .hyperram_ck(hyperram_ck),
        .hyperram_ck_n(hyperram_ck_n),
        .hyperram_rwds_out(hyperram_rwds_out),
        .hyperram_rwds_oe(hyperram_rwds_oe),
        .hyperram_do(hyperram_do),
        .hyperram_di(hyperram_di),
        .hyperram_d_oe(hyperram_d_oe),
        .hyperram_rst_n(hyperram_rst_n),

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
