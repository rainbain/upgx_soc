module top_level (
    output  wire     spi_miso,
    input wire     spi_mosi,
    input wire      spi_sck,
    input wire        spi_cs,

    inout wire gpio_led,
    input wire reset_btn
);

    //
    // Automatic Reset Generation
    //
    reg[2:0] counter;
    wire counter_full = &counter;
    always @ (posedge clk) begin
        if(~reset_btn)
            counter <= 0;
        else if(!counter_full)
            counter <= counter + 1;
    end

    wire rst_n = counter_full;

    //
    // 12 MHz Clock
    //
    wire clk;
    SB_HFOSC #(
        .CLKHF_DIV("0b01")  // 24 MHz
    ) hfosc_inst (
        .CLKHFPU(1'b1),  // power up
        .CLKHFEN(1'b1),  // enable
        .CLKHF(clk)
    );

    //
    // SoC
    //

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
