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

    // SoC Memory Bus
    wire[31:0] soc_address;
    wire[31:0] soc_write_data;
    wire[31:0] soc_read_data;
    wire[3:0] soc_write_mask;
    wire soc_mem_valid;
    wire soc_write_enable;
    wire soc_mem_ready;

    // Address Decoder
    wire[3:0] soc_region_address = soc_address[31:28];
    wire address_ram_enable = soc_mem_valid & (soc_region_address == 4'b0000);
    wire address_io_enable =  soc_mem_valid & (soc_region_address == 4'b0001);

    // IO Decoder
    wire[3:0] soc_io_region_address = soc_address[27:24];
    wire address_bootrom_enable = soc_mem_valid & address_io_enable & (soc_io_region_address == 4'b0000);
    wire address_spi_enable = soc_mem_valid & address_io_enable & (soc_io_region_address == 4'b0001);
    wire address_gpio_enable = soc_mem_valid & address_io_enable & (soc_io_region_address == 4'b0010);
    wire address_hyper_enable = soc_mem_valid & address_io_enable & (soc_io_region_address == 4'b0011);

    // Main SRAM
    wire[31:0] sram_read_data;
    wire sram_ready;
    soc_sram sram(
        .clk(clk),
        .address(soc_address[15:0]),
        .write_mask(soc_write_mask),
        .wren(soc_write_enable),
        .cs(address_ram_enable),
        .ready(sram_ready),

        .data_in(soc_write_data),
        .data_out(sram_read_data)
    );

    // Bootrom
    wire[31:0] bootrom_read_data;
    wire bootrom_ready;
    soc_rom bootrom(
        .clk(clk),
        .cs(address_bootrom_enable),
        .address(soc_address[9:0]),
        .data(bootrom_read_data),
        .ready(bootrom_ready)
    );

    // SoC SPI
    wire[31:0] spi_read_data;
    wire spi_ready;
    wire spi_interrupt;
    soc_spi spi(
        .clk(clk),
        .cs(address_spi_enable),
        .write_enable(soc_write_enable),
        .address(soc_address[9:0]),
        .data_in(soc_write_data),
        .data_out(spi_read_data),
        .ready(spi_ready),
        .interrupt(spi_interrupt),
        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs)
    );

    // GPIO
    wire[31:0] gpio_read_data;
    wire gpio_ready = 1'b1;
    soc_gpio gpio_controller(
        .clk(clk),
        .rst_n(rst_n),
        .cs(address_gpio_enable),
        .wren(soc_write_enable),
        .addr(soc_address[9:0]),
        .data_in(soc_write_data),
        .data_out(gpio_read_data),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe)
    );

    // Hyperram
    wire[31:0] hyper_read_data;
    wire hyper_ready;
    soc_demomem hyper(
        .clk(clk),
        .rst_n(rst_n),
        .cs(address_hyper_enable),
        .ready(hyper_ready),
        .wren(soc_write_enable),
        .addr(soc_address[9:0]),
        .data_in(soc_write_data),
        .data_out(hyper_read_data),

        .hyperram_cs_n(hyperram_cs_n),
        .hyperram_ck(hyperram_ck),
        .hyperram_ck_n(hyperram_ck_n),
        .hyperram_rwds_out(hyperram_rwds_out),
        .hyperram_rwds_oe(hyperram_rwds_oe),
        .hyperram_do(hyperram_do),
        .hyperram_di(hyperram_di),
        .hyperram_d_oe(hyperram_d_oe),
        .hyperram_rst_n(hyperram_rst_n)
    );

    // Crowbar
    assign soc_read_data = address_ram_enable ? sram_read_data :
                           address_bootrom_enable ? bootrom_read_data :
                           address_spi_enable ? spi_read_data  :
                           address_gpio_enable ? gpio_read_data :
                           address_hyper_enable ? hyper_read_data :
                           32'b0;
    
    assign soc_mem_ready = address_ram_enable ? sram_ready :
                           address_bootrom_enable ? bootrom_ready :
                           address_spi_enable ? spi_ready  :
                           address_gpio_enable ? gpio_ready :
                           address_hyper_enable ? hyper_ready :
                           1'b1;
    


    soc_cpu cpu(
        .clk(clk),
        .rst_n(rst_n),

        .valid(soc_mem_valid),
        .ready(soc_mem_ready),
        .wren(soc_write_enable),
        .address(soc_address),
        .write_data(soc_write_data),
        .write_mask(soc_write_mask),
        .read_data(soc_read_data)
    );

endmodule