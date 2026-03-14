`timescale 1ns/1ps
`default_nettype none

module soc_rom(
    input wire               clk,
    
    input  logic           valid,
    output logic           ready,
    input  logic[15:0]   address,
    output logic[31:0] read_data
);
    reg[31:0] rom_data[0:255];
    wire[7:0] rom_addr = address[7:0];

    always_ff @ (posedge clk) begin
        ready <= 0;
        if(valid) begin
            ready <= 1;
            read_data <= rom_data[rom_addr];
        end
    end

    initial begin
        $readmemh("boot/bootrom.mem", rom_data); 
    end
endmodule