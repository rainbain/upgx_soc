/*
 * soc_spi - Functional SPI wrapper for SoC
 * - Connects SB_SPI to a 32-bit system bus
 * - Master mode only, simplified edges and timing
 */

 `timescale 1ns/1ps

module soc_spi(
    input  wire           clk,
    input  wire            cs,
    input wire   write_enable,
    input  wire[9:0]  address,
    input  wire[31:0]  data_in,
    output wire[31:0] data_out,
    output wire         ready,
    output wire     interrupt,
    input wire        spi_miso,
    output wire       spi_mosi,
    output wire        spi_sck,
    output wire[3:0]    spi_cs
);
    // Make each 8 bit register appear as a 32 bit word.
    wire[7:0] reg_addr = address[9:2];
    wire[7:0] reg_data_in = data_in[7:0];
    wire[7:0] reg_data_out;
    assign data_out[7:0] = reg_data_out;
    assign data_out[31:8] = 24'b0;

    wire SPIWKUP;
    wire SO;
    wire SOE;
    wire MOE;
    wire MCSNOE0;
    wire MCSNOE1;
    wire MCSNOE2;
    wire MCSNOE3;
    SB_SPI sb_spi_inst(
        .SBCLKI(clk),
        .SBRWI(write_enable),
        .SBSTBI(cs),
        .SBADRI0(reg_addr[0]),
        .SBADRI1(reg_addr[1]),
        .SBADRI2(reg_addr[2]),
        .SBADRI3(reg_addr[3]),
        .SBADRI4(reg_addr[4]),
        .SBADRI5(reg_addr[5]),
        .SBADRI6(reg_addr[6]),
        .SBADRI7(reg_addr[7]),
        .SBDATI0(reg_data_in[0]),
        .SBDATI1(reg_data_in[1]),
        .SBDATI2(reg_data_in[2]),
        .SBDATI3(reg_data_in[3]),
        .SBDATI4(reg_data_in[4]),
        .SBDATI5(reg_data_in[5]),
        .SBDATI6(reg_data_in[6]),
        .SBDATI7(reg_data_in[7]),
        .SBDATO0(reg_data_out[0]),
        .SBDATO1(reg_data_out[1]),
        .SBDATO2(reg_data_out[2]),
        .SBDATO3(reg_data_out[3]),
        .SBDATO4(reg_data_out[4]),
        .SBDATO5(reg_data_out[5]),
        .SBDATO6(reg_data_out[6]),
        .SBDATO7(reg_data_out[7]),
        .SBACKO(ready),
        .SPIIRQ(interrupt),
        .SPIWKUP(SPIWKUP),
        .MI(spi_miso),
        .SO(SO),
        .SOE(SOE),
        .SI(1'b0),
        .MO(spi_mosi),
        .MOE(MOE),
        .SCKI(1'b0),
        .SCKO(spi_sck),
        .SCSNI(1'b0),
        .MCSNO0(spi_cs[0]),
        .MCSNO1(spi_cs[1]),
        .MCSNO2(spi_cs[2]),
        .MCSNO3(spi_cs[3]),
        .MCSNOE0(MCSNOE0),
        .MCSNOE1(MCSNOE1),
        .MCSNOE2(MCSNOE2),
        .MCSNOE3(MCSNOE3)
    );


endmodule