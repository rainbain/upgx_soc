`timescale 1ns/1ps
`default_nettype none

/* # Simple HyperRAM Controller
 * HyperRAM controller for ICE40UP5K.
 *
 * ## Overview
 * * Mimicking the DDR logic in fabric.
 * * Fixed burst size of 32 bytes for data.
 * * No write masking
*/

module mem_hyper(
    input wire clk,
    input wire rst_n,

    input logic[6:0]  data_latency,      // Clock edges till data (6 + (ce_latency * 2))

    output logic      hyperram_cs_n,
    output logic      hyperram_ck,
    output logic      hyperram_ck_n,
    output logic      hyperram_rwds_out,
    output logic      hyperram_rwds_oe,  // 0: Tristate, 1: Output
    output logic[7:0] hyperram_do,
    input  logic[7:0] hyperram_di,
    output logic      hyperram_d_oe,     // 0: Tristate, 1: Output
    output logic      hyperram_rst_n,

    input  logic       cmd_valid,
    output logic       cmd_ready,
    input  logic       cmd_wren,         // Write Enable: 0: Read, 1: Write
    input  logic       cmd_as,           // Address Space: 0: Memory (32 byte burst), 1: Registers (2 bytes)
    input  logic[25:0] cmd_address,      // In units of 16 bits

    input  logic[15:0]  din,             // The first din must become valid at the same time as the command.
    output logic        din_ready,

    output logic[15:0]  dout,
    output logic        dout_valid
);
    // Command
    logic wren;
    logic as;
    logic[25:0] address;
    logic[31:0] full_address;

    // Transfer state
    logic[6:0] transfer_counter;
    logic[3:0] burst_counter;
    logic transfer_active;
    logic transfer_data;
    logic data_byte_select;

    // 6:1 8 bit MUX for C/A data
    // This seems to be slightly smaller than a 48 bit shift register.
    logic[7:0] cad_data[0:5];
    always_comb begin
        // Command / Address
        full_address = {1'b0, address, 5'b00000};

        cad_data[0][7] = !wren;
        cad_data[0][6] = as;    // Address Space = 0: Memory Space, 1: Register Space
        cad_data[0][5] = 1;         // Burst Type = Linear Burst
        cad_data[0][4:0] = full_address[31:27];

        cad_data[1] = full_address[26:19];
        cad_data[2] = full_address[18:11];
        cad_data[3] = full_address[10:3];
        cad_data[4] = 0;           // Reserved
        cad_data[5][7:3] = 0;      // Reserved
        cad_data[5][2:0] =  full_address[2:0];
    end

    // I/O control of the HyperRAM
    always_comb begin
        // Signal Generation
        hyperram_rwds_out = 0;
        if(transfer_counter <= 5) begin
            // CA portion
            hyperram_d_oe = 1;
            hyperram_rwds_oe = 0;

            hyperram_do = cad_data[transfer_counter[2:0]];
        end else begin
            // Data portion
            hyperram_d_oe = wren;
            hyperram_rwds_oe = wren;

            // Send out on even/odd cycles
            hyperram_do = data_byte_select ? din[15:8] : din[7:0];
        end

        // Reset
        hyperram_rst_n = rst_n;
    end

    // Combination Transfer State and Control
    always_comb begin
        cmd_ready = !transfer_active;

        transfer_data = transfer_counter == data_latency;
        din_ready = transfer_data & data_byte_select & wren;
    end

    always_ff @ (posedge clk) begin
        if(~rst_n) begin
            transfer_active <= 0;
        end

        // Accept a transfer
        if(cmd_ready & cmd_valid) begin
            transfer_active <= 1;
            transfer_counter <= 0;

            wren <= cmd_wren;
            as <= cmd_as;
            address <= cmd_address;
        end

        // Transfer C/A
        if(transfer_active) begin
            if(!transfer_data)
                transfer_counter <= transfer_counter + 1;
        end

        // Transfer Data
        dout_valid <= 0;
        data_byte_select <= 0;
        if(transfer_data) begin
            // Receive
            if(!wren) begin
                if(!data_byte_select) begin
                    // First Half
                    dout[7:0] <= hyperram_di;
                end else begin
                    // Second Half
                    dout[15:8] <= hyperram_di;
                    dout_valid <= 1;
                end
            end

            // Next transfer
            if(data_byte_select) begin
                burst_counter <= burst_counter + 1;
                
                // End Transfer at end of burst, or if in register space
                if(burst_counter == 15) begin
                    transfer_active <= 0;
                    transfer_counter <= 0;
                    data_byte_select <= 0;
                end
            end


            data_byte_select <= ~data_byte_select;
        end else begin
            // Clear to zero when idle
            burst_counter <= 0;
        end
    end

    //
    // Clock Generation
    //

    always_comb begin
        hyperram_ck_n = ~hyperram_ck;
        hyperram_cs_n = ~transfer_active;
    end

    always_ff @ (negedge clk) begin
        if(transfer_active) begin
            hyperram_ck <= ~hyperram_ck;
        end else begin
            // Do not run clk when idle
            hyperram_ck <= 0;
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{hyperram_di};

endmodule
