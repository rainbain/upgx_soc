// SPI Core
// Simply just a wrapper on the hard SPI Block

`timescale 1ns/1ps
`default_nettype none

module soc_spi(
    input wire        clk,
    input wire        rst_n,

    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[7:0]  perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data,

    output logic       spi_miso,
    input  logic       spi_mosi,
    input  logic       spi_sck,
    input  logic       spi_cs
);
    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{rst_n, perf_write_data[15:8]};

    logic       valid;
    logic       wren;
    logic[7:0]  reg_addr;
    logic[7:0]  reg_data_in;
    logic[7:0]  reg_data_out;

    always_comb begin
        valid        = perf_valid;
        wren         = perf_wren;
        reg_addr     = perf_address;
        reg_data_in  = perf_write_data[7:0];
    end

    always_ff @(posedge clk) begin
        perf_rsp_valid <= 1'b0;
        if (perf_valid && perf_ready && !perf_wren) begin
            perf_rsp_data <= {8'b0, reg_data_out};
            perf_rsp_valid <= 1'b1;
        end
    end

    logic SPIIRQ;
    logic SPIWKUP;
    logic SOE;
    logic MO;
    logic MOE;
    logic MI;
    logic SCKO;
    logic MCSNOE0, MCSNOE1, MCSNOE2, MCSNOE3;
    logic MCSNO0,  MCSNO1,  MCSNO2,  MCSNO3;

    // Accept unused SB_SPI outputs
    logic _unused_spi;
    assign _unused_spi = &{SPIIRQ, SPIWKUP, SOE, MO, MOE, MI, SCKO,
                           MCSNOE0, MCSNOE1, MCSNOE2, MCSNOE3,
                           MCSNO0,  MCSNO1,  MCSNO2,  MCSNO3};
    
    always_comb begin
        MI = 0;
    end

    SB_SPI sb_spi_inst(
        .SBCLKI  (clk),
        .SBRWI   (wren),
        .SBSTBI  (valid),
        .SBADRI0 (reg_addr[0]),
        .SBADRI1 (reg_addr[1]),
        .SBADRI2 (reg_addr[2]),
        .SBADRI3 (reg_addr[3]),
        .SBADRI4 (reg_addr[4]),
        .SBADRI5 (reg_addr[5]),
        .SBADRI6 (reg_addr[6]),
        .SBADRI7 (reg_addr[7]),
        .SBDATI0 (reg_data_in[0]),
        .SBDATI1 (reg_data_in[1]),
        .SBDATI2 (reg_data_in[2]),
        .SBDATI3 (reg_data_in[3]),
        .SBDATI4 (reg_data_in[4]),
        .SBDATI5 (reg_data_in[5]),
        .SBDATI6 (reg_data_in[6]),
        .SBDATI7 (reg_data_in[7]),
        .SBDATO0 (reg_data_out[0]),
        .SBDATO1 (reg_data_out[1]),
        .SBDATO2 (reg_data_out[2]),
        .SBDATO3 (reg_data_out[3]),
        .SBDATO4 (reg_data_out[4]),
        .SBDATO5 (reg_data_out[5]),
        .SBDATO6 (reg_data_out[6]),
        .SBDATO7 (reg_data_out[7]),
        .SBACKO  (perf_ready),
        .SPIIRQ  (SPIIRQ),
        .SPIWKUP (SPIWKUP),
        .MI      (MI),
        .SO      (spi_miso),
        .SOE     (SOE),
        .SI      (spi_mosi),
        .MO      (MO),
        .MOE     (MOE),
        .SCKI    (spi_sck),
        .SCKO    (SCKO),
        .SCSNI   (spi_cs),
        .MCSNO0  (MCSNO0),
        .MCSNO1  (MCSNO1),
        .MCSNO2  (MCSNO2),
        .MCSNO3  (MCSNO3),
        .MCSNOE0 (MCSNOE0),
        .MCSNOE1 (MCSNOE1),
        .MCSNOE2 (MCSNOE2),
        .MCSNOE3 (MCSNOE3)
    );

endmodule
