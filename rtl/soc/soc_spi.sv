/*
 * soc_spi - Functional SPI wrapper for SoC
 * - Connects SB_SPI to a 32-bit system bus
 * - Master mode only, simplified edges and timing
 */

 `timescale 1ns/1ps
 `default_nettype none

module soc_spi(
    input wire clk,

    input  logic            valid,
    output logic            ready,
    input  logic             wren,
    input  logic[15:0]    address,
    input  logic[31:0] write_data,
    output logic[31:0]  read_data,

    output logic         spi_miso,
    input logic          spi_mosi,
    input logic           spi_sck,
    input logic            spi_cs,

    `ifdef VERILATOR
    output logic[7:0] spi_sim_tx,
    input  logic[7:0] spi_sim_rx,
    input  logic      spi_sim_transfer
    `endif
);
    logic[7:0] reg_addr;
    logic[7:0] reg_data_in;
    logic[7:0] reg_data_out;
    always_comb begin
        reg_addr = address[7:0];
        reg_data_in = write_data[7:0];
        read_data = {24'b0, reg_data_out};
    end

    wire SPIIRQ;
    wire SPIWKUP;
    wire SOE;
    wire MOE;
    wire MI;
    wire MO;
    wire MCSNOE0;
    wire MCSNOE1;
    wire MCSNOE2;
    wire MCSNOE3;

    wire[3:0] spi_cs_unused;
    wire SCKO;

    SB_SPI sb_spi_inst(
        .SBCLKI(clk),
        .SBRWI(wren),
        .SBSTBI(valid),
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
        .SPIIRQ(SPIIRQ),
        .SPIWKUP(SPIWKUP),
        .MI(MI),
        .SO(spi_miso),
        .SOE(SOE),
        .SI(spi_mosi),
        .MO(MO),
        .MOE(MOE),
        .SCKI(spi_sck),
        .SCKO(SCKO),
        .SCSNI(spi_cs),
        .MCSNO0(spi_cs_unused[0]),
        .MCSNO1(spi_cs_unused[1]),
        .MCSNO2(spi_cs_unused[2]),
        .MCSNO3(spi_cs_unused[3]),
        .MCSNOE0(MCSNOE0),
        .MCSNOE1(MCSNOE1),
        .MCSNOE2(MCSNOE2),
        .MCSNOE3(MCSNOE3),

        `ifdef VERILATOR
        .sim_tx(spi_sim_tx),
        .sim_rx(spi_sim_rx),
        .sim_transfer(spi_sim_transfer)
        `endif
    );


endmodule