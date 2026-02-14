`timescale 1ns/1ps

module soc_gpio(
    input  wire             clk, // Clock
    input  wire           rst_n, // Reset Active Low
    input  wire              cs, // Chip Select
    input  wire            wren, // Write Enable
    input  wire[9:0]       addr, // Address
    input  wire[31:0]   data_in, // Data In
    output wire[31:0]  data_out, // Data Out
    inout  wire[3:0]       gpio // GPIO
);
    wire[3:0] reg_addr = addr[5:2];

    assign data_out[3:0] = !wren ? (reg_addr == 4'b0000) ? gpio_direction :
                                   (reg_addr == 4'b0001) ? gpio :
                                   (reg_addr == 4'b0010) ? gpio : 0 : 0;
    assign data_out[31:4] = 28'b0;

    reg[3:0] gpio_direction;
    reg[3:0] gpio_out;

    assign gpio[0] = gpio_direction[0] ? gpio_out[0] : 1'bz;
    assign gpio[1] = gpio_direction[1] ? gpio_out[1] : 1'bz;
    assign gpio[2] = gpio_direction[2] ? gpio_out[2] : 1'bz;
    assign gpio[3] = gpio_direction[3] ? gpio_out[3] : 1'bz;


    always @ (posedge clk) begin
        if(~rst_n) begin
            // Reset logic included to prevent GPIO related explosions
            gpio_direction <= 4'b0000;
            gpio_out <= 4'b0000;
        end else begin
            if(reg_addr == 4'b0000) begin
                if(wren) gpio_direction <= data_in[3:0];
            end else if(reg_addr == 4'b0001) begin
                if(wren) gpio_out <= data_in[3:0];
            end
        end
    end
endmodule