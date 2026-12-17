// This module implements all the periferals of the CPU
// Routing Them Together

`timescale 1ns/1ps
`default_nettype none

module soc_perf(
    input wire         clk,
    input wire         rst_n,

    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[15:0] perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data,


    output logic       mmio_perf_valid,
    input  logic       mmio_perf_ready,
    output logic[7:0]  mmio_address,
    output logic       mmio_wren,
    output logic[15:0] mmio_write_data,

    input  logic       mmio_rsp_valid,
    input  logic[15:0] mmio_rsp_data,


    output logic[3:0]  gpio_oe,
    input  logic[3:0]  gpio_in,
    output logic[3:0]  gpio_out,

    output logic       spi_miso,
    input  logic       spi_mosi,
    input  logic       spi_sck,
    input  logic       spi_cs
);
    logic[7:0] base_addr;
    logic[7:0] local_addr;
    always_comb begin
        base_addr = perf_address[15:8];
        local_addr = perf_address[7:0];
    end

    //
    // 0x80000000 - 0x000002FC (0000 - 01FE)
    // SYSTEM ROM
    localparam ROM_BASE = 8'h00;
    logic       rom_switch;
    logic       rom_perf_valid;
    logic       rom_perf_ready;
    logic       rom_rsp_valid;
    logic[15:0] rom_rsp_data;
    soc_rom rom(
        .clk(clk),

        .perf_valid(rom_perf_valid),
        .perf_ready(rom_perf_ready),
        .perf_address(local_addr),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(rom_rsp_valid),
        .perf_rsp_data(rom_rsp_data)
    );


    //
    // 0x80000200 - 0x800003FE (0100 - 01FF)
    // CPU MMIO
    localparam MMIO_BASE = 8'h01;
    logic mmio_switch;
    always_comb begin
        mmio_address = local_addr;
        mmio_wren = perf_wren;
        mmio_write_data = perf_write_data;
    end

    //
    // 0x80000400 - 0x800005FE (0200 - 02FF)
    // GPIO Controller
    localparam GPIO_BASE = 8'h02;
    logic       gpio_switch;
    logic       gpio_perf_valid;
    logic       gpio_perf_ready;
    logic       gpio_rsp_valid;
    logic[15:0] gpio_rsp_data;
    soc_gpio gpio(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(gpio_perf_valid),
        .perf_ready(gpio_perf_ready),
        .perf_address(local_addr),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(gpio_rsp_valid),
        .perf_rsp_data(gpio_rsp_data),
        
        .gpio_oe(gpio_oe),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out)
    );

    //
    // 0x80000600 - 0x800007FE (0300 - 03FF)
    // GPIO Controller
    localparam SPI_BASE = 8'h03;
    logic       spi_switch;
    logic       spi_perf_valid;
    logic       spi_perf_ready;
    logic       spi_rsp_valid;
    logic[15:0] spi_rsp_data;
    soc_spi spi(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(spi_perf_valid),
        .perf_ready(spi_perf_ready),
        .perf_address(local_addr),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(spi_rsp_valid),
        .perf_rsp_data(spi_rsp_data),
        
        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs)
    );

    //
    // GPU Frontend
    localparam FRONTEND_BASE = 8'h04;
    logic       frontend_switch;
    logic       frontend_perf_valid;
    logic       frontend_perf_ready;
    logic       frontend_rsp_valid;
    logic[15:0] frontend_rsp_data;
    frontend_top frontend(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(frontend_perf_valid),
        .perf_ready(frontend_perf_ready),
        .perf_address(local_addr),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(frontend_rsp_valid),
        .perf_rsp_data(frontend_rsp_data)
    );

    //
    // Address Muxing
    // Combinational
    always_comb begin
        rom_switch = base_addr == ROM_BASE;
        mmio_switch = base_addr == MMIO_BASE;
        gpio_switch = base_addr == GPIO_BASE;
        spi_switch = base_addr == SPI_BASE;
        frontend_switch = base_addr == FRONTEND_BASE;

        rom_perf_valid = perf_valid && rom_switch;
        mmio_perf_valid = perf_valid && mmio_switch;
        gpio_perf_valid = perf_valid && gpio_switch;
        spi_perf_valid = perf_valid && spi_switch;
        frontend_perf_valid = perf_valid && frontend_switch;


        perf_ready = rom_switch ? rom_perf_ready :
                     mmio_switch ? mmio_perf_ready :
                     gpio_switch ? gpio_perf_ready :
                     spi_switch ? spi_perf_ready :
                     frontend_perf_ready;
        perf_rsp_valid = rom_switch ? rom_rsp_valid :
                         mmio_switch ? mmio_rsp_valid :
                         gpio_switch ? gpio_rsp_valid :
                         spi_switch ? spi_rsp_valid :
                         frontend_rsp_valid;
        perf_rsp_data = rom_switch ? rom_rsp_data :
                        mmio_switch ? mmio_rsp_data :
                        gpio_switch ? gpio_rsp_data :
                        spi_switch ? spi_rsp_data :
                        frontend_rsp_data;
    end

endmodule
