`timescale 1ns/1ps

module soc_rom(
    input wire          clk,
    input wire[9:0] address,
    input wire           cs,
    output reg[31:0]   data,
    output reg        ready
);
    reg[31:0] rom_data[0:255];
    wire[7:0] rom_addr = address[9:2];

    always @ (posedge clk) begin
        ready <= cs;

        if(cs) begin
            data <= rom_data[rom_addr];
        end
    end

    initial begin
        $readmemh("boot/bootrom.mem", rom_data); 
    end
endmodule