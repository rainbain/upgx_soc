module top_level (
    output  wire     spi_miso,
    input wire     spi_mosi,
    input wire      spi_sck,
    input wire        spi_cs,

    inout wire gpio_led,
    input wire reset_btn,

    output logic      hyperram_cs_n,
    output logic      hyperram_ck,
    output logic      hyperram_ck_n,
    inout  logic      hyperram_rwds,
    inout logic[7:0] hyperram_dq,
    output logic      hyperram_rst_n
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
        .CLKHF_DIV("0b10")  // 24 MHz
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

    wire hyperram_rwds_oe;
    wire hyperram_d_oe;
    wire [7:0] hyperram_di;
    wire [7:0] hyperram_do;
    wire hyperram_rwds_out;

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : dq_io
            SB_IO #(
                .PIN_TYPE(6'b1010_01), // Simple bidirectional
                .PULLUP(1'b0)
            ) dq_iobuf (
                .PACKAGE_PIN(hyperram_dq[i]),
                .OUTPUT_ENABLE(hyperram_d_oe),  // ACTIVE HIGH drive
                .D_OUT_0(hyperram_do[i]),
                .D_IN_0(hyperram_di[i])
            );
    end
    endgenerate

    SB_IO #(
        .PIN_TYPE(6'b1010_01),
        .PULLUP(1'b0)
    ) rwds_iobuf (
        .PACKAGE_PIN(hyperram_rwds),
        .OUTPUT_ENABLE(hyperram_rwds_oe),   // ACTIVE HIGH drive
        .D_OUT_0(hyperram_rwds_out)
    );

    soc_top soc(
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

        .gpio_in(soc_gpio_in),
        .gpio_out(soc_gpio_out),
        .gpio_oe(soc_gpio_oe),
        
        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs)
    );

endmodule
