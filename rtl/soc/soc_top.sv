`timescale 1ns/1ps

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
    


endmodule