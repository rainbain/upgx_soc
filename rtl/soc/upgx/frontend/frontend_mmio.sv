`timescale 1ns/1ps
`default_nettype none

// Implements the CPU memory mapped IO
// For the GPU frontend

module frontend_mmio(
    input wire         clk,
    input wire         rst_n,

    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[7:0]  perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data,


    output logic       local_rst_n,
    
    output logic       debug_mem_valid,
    output logic[7:0]  debug_mem_addr,
    output logic       debug_mem_wren,
    output logic[31:0] debug_mem_write_data,
    input  logic[31:0] debug_mem_read_data,

    input  logic       ls_halted
);
    localparam CONTROL_BASE           = 8'h00;
    localparam DEBUG_MEM_REQUEST_BASE = 8'h01;
    localparam DEBUG_MEM_DATA_LOW     = 8'h02;
    localparam DEBUG_MEM_DATA_HIGH    = 8'h03;

    always_comb begin
        perf_ready = 1'b1;
    end

    always_ff @(posedge clk) begin
        perf_rsp_valid <= 0;
        debug_mem_valid <= 1'b0;

        if(perf_valid && perf_ready) begin
            case(perf_address)
                CONTROL_BASE: begin
                    if(perf_wren) begin
                        local_rst_n <= perf_write_data[0];
                    end else begin
                        perf_rsp_data <= {14'b0, ls_halted, local_rst_n};
                    end
                end
                DEBUG_MEM_REQUEST_BASE: begin
                    if(perf_wren) begin
                        debug_mem_valid <= 1'b1;
                        debug_mem_addr <= perf_write_data[7:0];
                        debug_mem_wren <= perf_write_data[8];
                    end
                end
                DEBUG_MEM_DATA_LOW: begin
                    if(perf_wren) begin
                        debug_mem_write_data[15:0] <= perf_write_data;
                    end else begin
                        perf_rsp_data <= debug_mem_read_data[15:0];
                    end
                end
                DEBUG_MEM_DATA_HIGH: begin
                    if(perf_wren) begin
                        debug_mem_write_data[31:16] <= perf_write_data;
                    end else begin
                        perf_rsp_data <= debug_mem_read_data[31:16];
                    end
                end
                default: begin
                end
            endcase
            
            if(!perf_wren) begin
                perf_rsp_valid <= 1'b1;
            end
        end

        if(~rst_n) begin
            local_rst_n <= 1'b0;
        end
    end

endmodule
