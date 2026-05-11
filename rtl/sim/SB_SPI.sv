`timescale 1ns/1ps
`default_nettype none

module SB_SPI(
    input logic  SBCLKI,
    input logic  SBRWI,
    input logic  SBSTBI,
    input logic  SBADRI0,
    input logic  SBADRI1,
    input logic  SBADRI2,
    input logic  SBADRI3,
    input logic  SBADRI4,
    input logic  SBADRI5,
    input logic  SBADRI6,
    input logic  SBADRI7,
    input logic  SBDATI0,
    input logic  SBDATI1,
    input logic  SBDATI2,
    input logic  SBDATI3,
    input logic  SBDATI4,
    input logic  SBDATI5,
    input logic  SBDATI6,
    input logic  SBDATI7,
    output logic SBDATO0,
    output logic SBDATO1,
    output logic SBDATO2,
    output logic SBDATO3,
    output logic SBDATO4,
    output logic SBDATO5,
    output logic SBDATO6,
    output logic SBDATO7,
    output logic SBACKO,
    output logic SPIIRQ,
    output logic SPIWKUP,
    input  logic MI,
    output logic SO,
    output logic SOE,
    input  logic SI,
    output logic MO,
    output logic MOE,
    input  logic SCKI,
    output logic SCKO,
    input  logic SCSNI,
    output logic MCSNO0,
    output logic MCSNO1,
    output logic MCSNO2,
    output logic MCSNO3,
    output logic MCSNOE0,
    output logic MCSNOE1,
    output logic MCSNOE2,
    output logic MCSNOE3
);

    // Unused outputs
    always_comb begin
        SPIIRQ  = 0;
        SPIWKUP = 0;
        SO      = 0;
        SOE     = 0;
        MO      = 0;
        MOE     = 0;
        SCKO    = 0;
        MCSNO0  = 0;
        MCSNO1  = 0;
        MCSNO2  = 0;
        MCSNO3  = 0;
        MCSNOE0 = 0;
        MCSNOE1 = 0;
        MCSNOE2 = 0;
        MCSNOE3 = 0;
    end

    // Accept unused inputs
    logic _unused_ok;
    assign _unused_ok = &{MI, SI, SCKI, SCSNI};

    // Traditional signals
    logic clk;
    logic ready;
    logic valid;
    logic wren;
    logic[7:0] address;
    logic[7:0] read_data;
    logic[7:0] write_data;

    always_comb begin
        clk        = SBCLKI;
        SBACKO     = ready;
        valid      = SBSTBI;
        wren       = SBRWI;
        address    = {SBADRI7, SBADRI6, SBADRI5, SBADRI4,
                      SBADRI3, SBADRI2, SBADRI1, SBADRI0};
        write_data = {SBDATI7, SBDATI6, SBDATI5, SBDATI4,
                      SBDATI3, SBDATI2, SBDATI1, SBDATI0};
        SBDATO0    = read_data[0];
        SBDATO1    = read_data[1];
        SBDATO2    = read_data[2];
        SBDATO3    = read_data[3];
        SBDATO4    = read_data[4];
        SBDATO5    = read_data[5];
        SBDATO6    = read_data[6];
        SBDATO7    = read_data[7];
    end

    logic SEL_TXDR;
    logic SEL_RXDR;
    logic SEL_SR;

    logic[7:0] TXDR;
    logic[7:0] RXDR;
    logic[7:0] SR;

    logic TRDY;
    logic RRDY;

    /* verilator lint_off PROCASSINIT */
    logic TXDR_ready = 1'b1;
    logic RXDR_ready = 1'b0;
    /* verilator lint_on PROCASSINIT */
    
    always_comb begin
        SEL_TXDR = (address == 8'hD);
        SEL_RXDR = (address == 8'hE);
        SEL_SR   = (address == 8'hC);

        TRDY = TXDR_ready;
        RRDY = RXDR_ready;

        SR = {3'b000, TRDY, RRDY, 3'b000};

        ready     = 1;
        read_data = (valid & !wren) ?
                    SEL_TXDR ? TXDR :
                    SEL_RXDR ? RXDR :
                    SEL_SR   ? SR   :
                    8'h00 : 8'h00;
    end

    always_ff @(posedge clk) begin
        // Firmware wrote TXDR — latch it, mark TX busy
        if (valid && wren && SEL_TXDR) begin
            TXDR       <= write_data;
            TXDR_ready <= 1'b0;
        end

        // Firmware read RXDR — clear RRDY
        if (valid && !wren && SEL_RXDR)
            RXDR_ready <= 1'b0;
    end

    // Inject a byte for firmware to receive (sets RRDY)
    task automatic spi_master_tx(input logic[7:0] tx_byte);
        // Wait until any previous RX byte has been consumed
        wait (!RXDR_ready);
        @(posedge clk);
        $display("[%0t] SPI_SIM TX: 0x%02X", $time, tx_byte);
        RXDR       = tx_byte;
        RXDR_ready = 1'b1;
        // Wait for firmware to read it
        wait (!RXDR_ready);
        @(posedge clk);
    endtask

    // Collect a byte the firmware has written into TXDR
    task automatic spi_master_rx(output logic[7:0] rx_byte);
        // Signal TX is free so firmware will write
        TXDR_ready = 1'b1;
        // Also post a dummy RX byte so firmware's RRDY wait passes
        wait (!RXDR_ready);
        @(posedge clk);
        RXDR       = 8'h00;
        RXDR_ready = 1'b1;
        // Wait for firmware to read it (clears RRDY) and write TXDR (clears TXDR_ready)
        wait (!RXDR_ready);
        wait (!TXDR_ready);
        @(posedge clk);
        rx_byte = TXDR;
        $display("[%0t] SPI_SIM RX: 0x%02X", $time, rx_byte);
    endtask

    // -------------------------------------------------------------------------
    // Protocol test: every 2000 clk ticks, send command 0x01, read back a
    // length byte, then read that many bytes and print them as a string.
    // -------------------------------------------------------------------------
    localparam SPI_CMD_QUERY = 8'h01;
    localparam SIM_POLL_TICKS = 2000;

    initial begin
        logic[7:0] length;
        logic[7:0] ch;
        string     result;

        forever begin
            repeat (SIM_POLL_TICKS) @(posedge clk);

            $display("[%0t] SPI_SIM: sending query command 0x%02X", $time, SPI_CMD_QUERY);
            spi_master_tx(SPI_CMD_QUERY);

            spi_master_rx(length);
            $display("[%0t] SPI_SIM: response length = %0d", $time, length);

            result = "";
            repeat ({24'h0, length}) begin
                spi_master_rx(ch);
                result = {result, string'(ch)};
            end

            $display("[%0t] SPI_SIM: response = \"%s\"", $time, result);
        end
    end

endmodule
