// This module implements the GPIO peripheral
// Its mapped in by the SoC
// Register Map
// ------------
//   Full Address   perf_address[7:0]   Register
//   0x80000400     0x00                GPIO Direction     — read/write
//                                        [3:0] = gpio_oe: per-pin output enable
//                                                0 = input, 1 = output
//   0x80000402     0x01                GPIO Input         — read only
//                                        [3:0] = gpio_in: sampled pin state
//   0x80000404     0x02                GPIO Output        — read/write
//                                        [3:0] = gpio_out: driven pin state
//

`timescale 1ns/1ps
`default_nettype none

module soc_gpio(
    input wire        clk,
    input wire        rst_n,
    
    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[7:0]  perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data,

    output logic[3:0]  gpio_oe,
    input  logic[3:0]  gpio_in,
    output logic[3:0]  gpio_out
);
    localparam DIR_BASE = 8'h00;
    localparam IN_BASE  = 8'h01;
    localparam OUT_BASE = 8'h02;

    always_ff @(posedge clk) begin
        perf_rsp_valid <= 1'b0;

        if(perf_valid && perf_ready) begin
            case(perf_address)
                DIR_BASE: begin
                    if(perf_wren) begin
                        gpio_oe <= perf_write_data[3:0];
                    end else begin
                        perf_rsp_data <= {12'h0, gpio_oe};
                    end
                end

                IN_BASE: begin
                    if(!perf_wren) begin
                        perf_rsp_data <= {12'h0, gpio_in};
                    end
                end

                OUT_BASE: begin
                    if(perf_wren) begin
                        gpio_out <= perf_write_data[3:0];
                    end else begin
                        perf_rsp_data[3:0] <= gpio_out;
                    end
                end

                default: begin
                end
            endcase

             if(!perf_wren) begin
                perf_rsp_valid <= 1'b1;
            end
        end

        if(!rst_n) begin
            gpio_oe <= 0;
        end
    end

    always_comb begin
        perf_ready = 1;
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{perf_write_data[15:4]};

endmodule
