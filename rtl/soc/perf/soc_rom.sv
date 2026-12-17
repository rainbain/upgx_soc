// This implements a simple bootrom that can initalize the system and get it ready
// for action.
`timescale 1ns/1ps
`default_nettype none

module soc_rom(
    input wire        clk,
    
    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[7:0]  perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data
);
    reg[15:0] rom_data[0:255];

    always_comb begin
        perf_ready = 1'b1;
    end

    always_ff @ (posedge clk) begin
        perf_rsp_valid <= 1'b0;
        if(perf_valid && !perf_wren) begin
            perf_rsp_data <= rom_data[perf_address];
            perf_rsp_valid <= 1'b1;
        end
    end

    initial begin
        $readmemh("boot/bootrom.mem", rom_data); 
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{perf_write_data};
endmodule
