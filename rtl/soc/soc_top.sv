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
    output wire[3:0] gpio_oe
);

    // SoC Memory Bus
    wire[31:0] soc_address;
    wire[31:0] soc_write_data;
    wire[31:0] soc_read_data;
    wire[3:0] soc_write_mask;
    wire soc_mem_valid;
    wire soc_write_enable = |soc_write_mask; // Any bits makes it a write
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

    // Crowbar
    assign soc_read_data = address_ram_enable ? sram_read_data :
                           address_bootrom_enable ? bootrom_read_data :
                           address_spi_enable ? spi_read_data  :
                           address_gpio_enable ? gpio_read_data :
                           32'b0;
    
    assign soc_mem_ready = address_ram_enable ? sram_ready :
                           address_bootrom_enable ? bootrom_ready :
                           address_spi_enable ? spi_ready  :
                           address_gpio_enable ? gpio_ready :
                           1'b1;

    wire trap; // Uunused
    wire mem_instr; // Unused
    wire mem_la_read; // Unused
    wire mem_la_write; // Unused
    wire[31:0] mem_la_addr; // Unused
    wire[31:0] mem_la_wdata; // Unused
    wire[3:0] mem_la_wstrb; // Unused
    wire pcpi_valid; // Unused
    wire[31:0] pcpi_insn; // Unused
    wire[31:0] pcpi_rs1; // Unused
    wire[31:0] pcpi_rs2; // Unused
    wire pcpi_wr = 1'b0; // Unused
    wire[31:0] pcpi_rd = 32'b0; // Unused
    wire pcpi_wait; // Unused
    wire pcpi_ready; // Unused
    wire[31:0] irq = 32'b0; // Unused
    wire[31:0] eoi; // Unused
    wire trace_valid; // Unused
    wire[35:0] trace_data; // Unused

    picorv32 #(
        .PROGADDR_RESET(32'h10000000)
    ) cpu(
        .clk(clk),
        .resetn(rst_n),
        .trap(trap),

        .mem_valid(soc_mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(soc_mem_ready),

        .mem_addr(soc_address),
        .mem_wdata(soc_write_data),
        .mem_wstrb(soc_write_mask),
        .mem_rdata(soc_read_data),

        .mem_la_read(mem_la_read),
        .mem_la_write(mem_la_write),
        .mem_la_addr(mem_la_addr),
        .mem_la_wdata(mem_la_wdata),
        .mem_la_wstrb(mem_la_wstrb),

        .pcpi_valid(pcpi_valid),
        .pcpi_insn(pcpi_insn),
        .pcpi_rs1(pcpi_rs1),
        .pcpi_rs2(pcpi_rs2),
        .pcpi_wr(pcpi_wr),
        .pcpi_rd(pcpi_rd),
        .pcpi_wait(pcpi_wait),
        .pcpi_ready(pcpi_ready),

        .irq(irq),
        .eoi(eoi),

        .trace_valid(trace_valid),
        .trace_data(trace_data)
    );

endmodule