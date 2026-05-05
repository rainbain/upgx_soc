`timescale 1ns/1ps
`default_nettype none

module soc_perf(
    input wire                clk,
    input wire              rst_n,

    input  logic         cmd_valid,
    output logic         cmd_ready,
    input  logic          cmd_wren,
    input  logic[28:0] cmd_address,
    input  logic[31:0]    cmd_data,

    output logic         rsp_valid,
    output logic[31:0]    rsp_data,

    output logic       mnt_cmd_valid,
    input  logic       mnt_cmd_ready,
    output logic[2:0]  mnt_cmd_index,
    output logic       mnt_cmd_flush,

    output logic[6:0]  mem_data_latency,
    output logic       mem_as,

    output logic[3:0]     gpio_out,
    input  logic[3:0]      gpio_in,
    output logic[3:0]      gpio_oe,

    output logic          spi_miso,
    input  logic          spi_mosi,
    input  logic           spi_sck,
    input  logic            spi_cs,
    
    `ifdef VERILATOR
    output logic[7:0] spi_sim_tx,
    input  logic[7:0] spi_sim_rx,
    input  logic      spi_sim_transfer
    `endif
);

    //
    // Periferal Bus
    // Simplified bus
    //

    logic            perf_valid;
    logic            perf_ready;
    logic[15:0]    perf_address;
    logic[3:0]      perf_select;
    logic             perf_wren;
    logic[31:0]  perf_read_data;
    logic[31:0] perf_write_data;

    reg transaction;
    always_ff @(posedge clk) begin
        // Begin Transaction
        if(cmd_valid && cmd_ready) begin
            transaction <= 1;
            perf_address <= cmd_address[15:0];
            perf_select <= cmd_address[19:16];
            perf_wren <= cmd_wren;
            perf_write_data <= cmd_data;
        end

        // End Transaction
        rsp_valid <= 0;
        if(perf_valid && perf_ready) begin
            transaction <= 0;

            // Generate response if needed
            if(!perf_wren) begin
                rsp_valid <= 1;
                rsp_data <= perf_read_data;
            end
        end

        if(~rst_n) begin
            transaction <= 0;
        end
    end

    always_comb begin
        // External bus ready when perf bus not active
        cmd_ready = !transaction;

        // Perf bus valid during a transaction
        perf_valid = transaction;
    end

    //
    // Address decoder
    //
    logic            rom_select;
    logic             rom_valid;
    logic             rom_ready;
    logic[31:0]   rom_read_data;

    logic            mem_select;
    logic             mem_valid;
    logic             mem_ready;
    logic[31:0]   mem_read_data;

    logic           gpio_select;
    logic            gpio_valid;
    logic            gpio_ready;
    logic[31:0]  gpio_read_data;

    logic            spi_select;
    logic             spi_valid;
    logic             spi_ready;
    logic[31:0]   spi_read_data;

    always_comb begin
        rom_select = perf_select == 4'h0;
        rom_valid = rom_select & perf_valid;

        mem_select = perf_select == 4'h1;
        mem_valid = mem_select & perf_valid;

        gpio_select = perf_select == 4'h2;
        gpio_valid = gpio_select & perf_valid;

        spi_select = perf_select == 4'h3;
        spi_valid = spi_select & perf_valid;

        perf_ready = rom_select ? rom_ready :
                     mem_select ? mem_ready :
                    gpio_select ? gpio_ready :
                    spi_select ? spi_ready :
                    1'b1;
        perf_read_data = rom_select ? rom_read_data :
                         mem_select ? mem_read_data :
                         gpio_select ? gpio_read_data :
                         spi_read_data;
    end

    //
    // Boot ROM
    //
    soc_rom rom(
        .clk(clk),
        
        .valid(rom_valid),
        .ready(rom_ready),
        .address(perf_address),
        .read_data(rom_read_data)
    );

    //
    // Memory Control Interface
    //
    soc_memctl memctl(
        .clk(clk),
        
        .valid(mem_valid),
        .ready(mem_ready),
        .wren(perf_wren),
        .address(perf_address),
        .read_data(mem_read_data),
        .write_data(perf_write_data),

        .mnt_cmd_valid(mnt_cmd_valid),
        .mnt_cmd_ready(mnt_cmd_ready),
        .mnt_cmd_index(mnt_cmd_index),
        .mnt_cmd_flush(mnt_cmd_flush),

        .mem_data_latency(mem_data_latency),
        .mem_as(mem_as)
    );

    //
    // GPIO
    //
    soc_gpio gpio(
        .clk(clk),
        .rst_n(rst_n),

        .valid(gpio_valid),
        .ready(gpio_ready),
        .wren(perf_wren),
        .address(perf_address),
        .write_data(perf_write_data),
        .read_data(gpio_read_data),

        .gpio_out(gpio_out),
        .gpio_in(gpio_in),
        .gpio_oe(gpio_oe)
    );

    //
    // SPI
    //
    soc_spi spi(
        .clk(clk),

        .valid(spi_valid),
        .ready(spi_ready),
        .wren(perf_wren),
        .address(perf_address),
        .write_data(perf_write_data),
        .read_data(spi_read_data),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sck(spi_sck),
        .spi_cs(spi_cs),

        `ifdef VERILATOR
        .spi_sim_tx(spi_sim_tx),
        .spi_sim_rx(spi_sim_rx),
        .spi_sim_transfer(spi_sim_transfer)
        `endif
    );

endmodule