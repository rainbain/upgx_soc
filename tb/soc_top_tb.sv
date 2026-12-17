// This module is the top level simulation for the System CPU
// Its not a fuzzer, just a smoke test.

`timescale 1ns/1ps
`default_nettype none

module soc_top_tb;
    logic      clk;
    logic      rst_n;


    logic      hyperram_cs_n;
    logic      hyperram_ck;
    logic      hyperram_ck_n;
    logic      hyperram_rwds_out;
    logic      hyperram_rwds_oe;
    logic[7:0] hyperram_do;
    logic[7:0] hyperram_di;
    logic      hyperram_d_oe;
    logic      hyperram_rst_n;

    logic[3:0]  gpio_oe;
    logic[3:0]  gpio_in;
    logic[3:0]  gpio_out;

    logic       spi_miso;
    logic       spi_mosi;
    logic       spi_sck;
    logic       spi_cs;

    soc_top dut(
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

        .gpio_oe(gpio_oe),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs)
    );

    always_comb begin
        hyperram_di = 0;
        spi_mosi = 0;
        spi_sck = 0;
        spi_cs = 0;
    end
    
    //
    // GPIO Logging
    /* verilator lint_off SYNCASYNCNET */
    always @(gpio_oe or gpio_out or gpio_in) begin
        $display("[%0t] GPIO CHANGE: OE=%04b OUT=%04b IN=%04b", $time, gpio_oe, gpio_out, gpio_in);
    end
    /* verilator lint_on SYNCASYNCNET */

    // GPIO loopback: inputs are outputs masked by OE (outputs drive inputs where enabled)
    always_comb begin
        gpio_in = gpio_out & gpio_oe;
    end


    //
    // SoC Testing
    // Thats about it!
    initial begin
        //$dumpfile("simulation.vcd");
        //$dumpvars(0, soc_top_tb);

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        $display("Begin Smoke Test");

        // Run CPU for 100 cycles
        repeat(10000000) @(posedge clk);

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{hyperram_cs_n, hyperram_ck, hyperram_ck_n, hyperram_rwds_out, hyperram_rwds_oe,
    hyperram_do, hyperram_d_oe, hyperram_rst_n, spi_miso};

endmodule
