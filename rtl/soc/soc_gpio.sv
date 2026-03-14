`timescale 1ns/1ps
`default_nettype none

module soc_gpio(
    input wire                clk,
    input wire              rst_n,

    input  logic             valid,
    output logic             ready,
    input  logic              wren,
    input  logic[15:0]     address,
    input  logic[31:0]  write_data,
    output logic[31:0]   read_data,

    output logic[3:0]     gpio_out,
    input  logic[3:0]      gpio_in,
    output logic[3:0]      gpio_oe
);

    always_comb begin
        ready = 1'b1; // Always 1 cycle.
    end

    // Address decoder
    wire[1:0] reg_addr  = address[1:0];
    wire      REG_OUT   = reg_addr == 2'h0;
    wire      REG_IN    = reg_addr == 2'h1;
    wire      REG_OE    = reg_addr == 2'h2;

    // Register Read
    always_comb begin
        if(REG_OUT)
            read_data = {28'd0, gpio_out };
        else if(REG_IN)
            read_data = {28'd0, gpio_in };
        else
            read_data = {28'd0, gpio_oe };
    end


    always_ff @ (posedge clk) begin
        if(valid && wren) begin
            if(REG_OUT)
                gpio_out <= write_data[3:0];
            else if(REG_OE)
                gpio_oe <= write_data[3:0];
        end

        if(~rst_n) begin
            gpio_oe <= 4'b0;
        end
    end

endmodule