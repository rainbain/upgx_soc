`timescale 1ns/1ps

module top_level_sim (
    input  wire          clk,
    input  wire        rst_n,

    output wire    spi_miso,
    input wire     spi_mosi,
    input wire      spi_sck,
    input wire       spi_cs,

    inout wire gpio_led
);
    wire[3:0] soc_gpio_in = {2'b0, gpio_led, 1'b0};
    wire[3:0] soc_gpio_out;
    wire[3:0] soc_gpio_oe;

    assign gpio_led = soc_gpio_oe[1] ? soc_gpio_out[1] : 1'bz;

    soc_top topy(
        .clk(clk),
        .rst_n(rst_n),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs),

        .gpio_in(soc_gpio_in),
        .gpio_out(soc_gpio_out),
        .gpio_oe(soc_gpio_oe)
    );

endmodule