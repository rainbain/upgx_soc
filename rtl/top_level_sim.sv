`timescale 1ns/1ps

module top_level_sim (
    input  wire          clk,
    input  wire        rst_n,

    input  wire     spi_miso,
    output wire     spi_mosi,
    output wire      spi_sck,
    output wire[3:0]  spi_cs,

    inout wire[3:0] gpio
);
    soc_top topy(
        .clk(clk),
        .rst_n(rst_n),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs),

        .gpio(gpio)
    );

endmodule