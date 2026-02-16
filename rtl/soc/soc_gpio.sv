`timescale 1ns/1ps

module soc_gpio(
    input  wire             clk, // Clock
    input  wire           rst_n, // Reset Active Low
    input  wire              cs, // Chip Select
    input  wire            wren, // Write Enable
    input  wire[9:0]       addr, // Address
    input  wire[31:0]   data_in, // Data In
    output wire[31:0]  data_out, // Data Out

    output reg[3:0]   gpio_out,
    output reg[3:0]    gpio_oe,
    input wire[3:0]    gpio_in
);
    wire[3:0] reg_addr = addr[5:2];

    assign data_out[3:0] = !wren ? (reg_addr == 4'b0000) ? gpio_oe :
                                   (reg_addr == 4'b0001) ? gpio_in :
                                   (reg_addr == 4'b0010) ? gpio_in : 0 : 0;
    assign data_out[31:4] = 28'b0;

    always @ (posedge clk) begin
        if(~rst_n) begin
            // Reset logic included to prevent GPIO related explosions
            gpio_oe <= 4'b0010;
            gpio_out <= 4'b0010;
        end else begin
            if(cs) begin
                if(reg_addr == 4'b0000) begin
                    if(wren) gpio_oe <= data_in[3:0];
                end else if(reg_addr == 4'b0001) begin
                    if(wren) gpio_out <= data_in[3:0];
                end
            end
        end
    end
endmodule