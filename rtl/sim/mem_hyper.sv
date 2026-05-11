`timescale 1ns/1ps
`default_nettype none

// # Simple HyperRAM Controller Simulation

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
    // Dont drive anything
    always_comb begin
        hyperram_cs_n = 0;
        hyperram_ck = 0;
        hyperram_ck_n = 0;
        hyperram_rwds_out = 0;
        hyperram_rwds_oe = 0;
        hyperram_do = 0;
        hyperram_d_oe = 0;
        hyperram_rst_n = 0;
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{hyperram_di};

    // Log data latency changes
    always @(data_latency) begin
        $display("[mem_hyper] data_latency changed to %0d", data_latency);
    end

    logic[15:0] memory[0:33554432]; // 64 MB
    
    logic[3:0] burst_counter;

    logic wren;
    logic as;
    logic[25:0] address;

    wire[25:0] burst_address = {address, burst_counter}[25:0];

    always_ff @ (posedge clk) begin
        // Accept transfers
        if(cmd_ready && cmd_valid) begin
            cmd_ready <= 0;
            wren <= cmd_wren;
            as <= cmd_as;
            address <= cmd_address;
            burst_counter <= 0;

            // Log control register transfers
            if(cmd_wren && cmd_as) begin
                $display("[mem_hyper] Control register write started: addr=0x%07X", cmd_address);
            end
        end

        // Write Data
        din_ready <= 0;
        if(!cmd_ready && wren) begin
            din_ready <= 1;
            if(din_ready) begin
                memory[burst_address] <= din;
                burst_counter <= burst_counter + 1;

                // Log control register data
                if(as) begin
                    $display("[mem_hyper] Control register word [%0d]: 0x%04X", burst_counter, din);
                end

                if(burst_counter == 15) begin
                    din_ready <= 0;
                    cmd_ready <= 1;
                end
            end
        end

        // Read Data
        dout_valid <= 0;
        if(!cmd_ready && !wren) begin
            dout_valid <= 1;
            dout <= memory[burst_address];
            burst_counter <= burst_counter + 1;

            if(burst_counter == 15) begin
                cmd_ready <= 1;
            end
        end

        if(!rst_n) begin
            cmd_ready <= 1;
        end
    end

    //initial begin
    //    $readmemh("testboot/testboot.mem", memory); 
    //end

endmodule
