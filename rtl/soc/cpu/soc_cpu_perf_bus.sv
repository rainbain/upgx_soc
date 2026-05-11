// This module runs the perfiferal bus of the CPU
// This is a low speed bus for accessing external hardware.
// Its like a lighter AXI-Lite in concept
// This module will not become ready again until a transfer is used
// Such, this modules ready signal may be used to mux the responses to the core
// As no more responses will come once the module becomes ready.

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_perf_bus(
    input wire         clk,
    input wire         rst_n,

    input  logic       i_valid,
    output logic       i_ready,
    input  logic[31:0] i_addr,
    input  logic       i_wren,
    input  logic[15:0] i_write_data,
    input  logic[1:0]  i_write_mask,

    output logic       i_rsp_valid,
    output logic[15:0] i_rsp_data,


    input  logic       d_valid,
    output logic       d_ready,
    input  logic[31:0] d_addr,
    input  logic       d_wren,
    input  logic[15:0] d_write_data,
    input  logic[1:0]  d_write_mask,

    output logic       d_rsp_valid,
    output logic[15:0] d_rsp_data,


    output logic       perf_valid,
    input  logic       perf_ready,
    output logic[15:0] perf_address,
    output logic       perf_wren,
    output logic[15:0] perf_write_data,

    input  logic       perf_rsp_valid,
    input  logic[15:0] perf_rsp_data,

    output logic       fence
);
    reg ready;
    reg dbus_switch;

    reg[15:0] rsp_data;

    always_comb begin
        fence = !ready;

        d_ready = ready;
        i_ready = ready && !d_valid;

        d_rsp_data = rsp_data;
        i_rsp_data = rsp_data;
    end

    always_ff @(posedge clk) begin
        // Accept incoming command
        if(d_ready && d_valid) begin
            if(!d_wren || (d_write_mask != 0)) begin
                ready <= 1'b0;
                dbus_switch <= 1'b1;
                perf_valid <= 1'b1;
                perf_address <= d_addr[16:1];
                perf_wren <= d_wren;
                perf_write_data <= d_write_data;
            end
        end else if(i_ready && i_valid) begin
            if(!i_wren || (i_write_mask != 0)) begin
                ready <= 1'b0;
                dbus_switch <= 1'b0;
                perf_valid <= 1'b1;
                perf_address <= i_addr[16:1];
                perf_wren <= i_wren;
                perf_write_data <= i_write_data;
            end
        end else if(perf_ready && perf_valid) begin
            perf_valid <= 1'b0;

            // If this was a write, then were done
            if(perf_wren) begin
                ready <= 1'b1;
            end
        end

        // Then send response
        i_rsp_valid <= 1'b0;
        d_rsp_valid <= 1'b0;
        if(perf_rsp_valid) begin
            rsp_data <= perf_rsp_data;
            i_rsp_valid <= !dbus_switch;
            d_rsp_valid <= dbus_switch;

            ready <= 1'b1;
        end

        if(~rst_n) begin
            ready <= 1'b1;
            perf_valid <= 1'b0;
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{i_addr[31:17], i_addr[0], d_addr[31:17], d_addr[0]};
endmodule
