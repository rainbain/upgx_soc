`timescale 1ns/1ps
`default_nettype none

module frontend_top(
        input wire         clk,
        input wire         rst_n,

        input  logic       perf_valid,
        output logic       perf_ready,
        input  logic[7:0]  perf_address,
        input  logic       perf_wren,
        input  logic[15:0] perf_write_data,

        output logic       perf_rsp_valid,
        output logic[15:0] perf_rsp_data
);
    //
    // Frontend MMIO
    // Used so the CPU may access the frontend
    logic       local_rst_n;

    logic       debug_mem_valid;
    logic[7:0]  debug_mem_addr;
    logic       debug_mem_wren;
    logic[31:0] debug_mem_write_data;
    logic[31:0] debug_mem_read_data;

    logic       ls_halted;
    frontend_mmio mmio(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(perf_valid),
        .perf_ready(perf_ready),
        .perf_address(perf_address),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),
        
        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data),

        .local_rst_n(local_rst_n),

        .debug_mem_valid(debug_mem_valid),
        .debug_mem_addr(debug_mem_addr),
        .debug_mem_wren(debug_mem_wren),
        .debug_mem_write_data(debug_mem_write_data),
        .debug_mem_read_data(debug_mem_read_data),

        .ls_halted(ls_halted)
    );

    //
    // Frontend Sequencer
    // Generates all the control signals using microcode
    logic       reg_dsp_valid;
    logic[2:0]  reg_dsp_opcode;
    logic       reg_dsp_clear;
    logic[1:0]  reg_dsp_a_select;
    logic[1:0]  reg_dsp_b_select;
    logic[1:0]  dsp_result_format;

    logic       ls_mem_valid;
    logic       ls_mem_wren;
    logic       ls_reg_valid;
    logic       ls_reg_wren;
    logic[2:0]  ls_select;
    logic[7:0]  ls_address;
    logic       ls_load_result;
    frontend_sequencer sequencer(
        .clk(clk),
        .rst_n(local_rst_n),

        .dsp_valid(reg_dsp_valid),
        .dsp_opcode(reg_dsp_opcode),
        .dsp_clear(reg_dsp_clear),
        .dsp_a_select(reg_dsp_a_select),
        .dsp_b_select(reg_dsp_b_select),
        .dsp_result_format(dsp_result_format),

        .ls_mem_valid(ls_mem_valid),
        .ls_mem_wren(ls_mem_wren),
        .ls_reg_valid(ls_reg_valid),
        .ls_reg_wren(ls_reg_wren),
        .ls_select(ls_select),
        .ls_address(ls_address),
        .ls_load_result(ls_load_result),

        .ls_halted(ls_halted)
    );

    // Pipeline stage for LS load request
    logic      ls_reg_valid_p;
    logic      ls_reg_wren_p;
    logic[2:0] ls_select_p;
    logic      ls_load_result_p;
    logic[31:0] ls_load_result_value_p;
    always_ff @(posedge clk) begin
        ls_reg_valid_p <= 1'b0;
        if(ls_reg_valid) begin
            ls_reg_valid_p <= 1'b1;
            ls_reg_wren_p <= ls_reg_wren;
            ls_select_p <= ls_select;
            ls_load_result_p <= ls_load_result;
            ls_load_result_value_p <= dsp_result;
        end
    end

    //
    // Frontend Register Page
    // Holds 16 bit registers X, Y, Z, W, and 32 bit ones G0, G1, G2, G3

    logic[15:0] dsp_a;
    logic[31:0] dsp_b;
    logic[31:0] ls_reg_write_data_p;

    frontend_reg page(
        .clk(clk),

        .dsp_valid(reg_dsp_valid),
        .dsp_a_select(reg_dsp_a_select),
        .dsp_a(dsp_a),
        .dsp_b_select(reg_dsp_b_select),
        .dsp_b(dsp_b),

        .ls_valid(ls_reg_valid_p),
        .ls_wren(ls_reg_wren_p),
        .ls_select(ls_select_p),
        .ls_write_data(ls_reg_write_data_p)
    );

    // Pipeline stage for DSP operation after reg page lookup
    logic       dsp_valid;
    logic[2:0]  dsp_opcode;
    logic       dsp_clear;

    always_ff @( posedge clk ) begin
        dsp_valid <= reg_dsp_valid;
        dsp_opcode <= reg_dsp_opcode;
        dsp_clear <= reg_dsp_clear;
    end

    //
    // Frontend DSP
    // This is the main ALU
    logic[31:0] dsp_result;

    frontend_alu alu(
        .clk(clk),

        .input_a(dsp_a),
        .input_b(dsp_b),
        .input_valid(dsp_valid),
        .accumulator_clear(dsp_clear),
        .opcode(dsp_opcode),

        .result(dsp_result),
        .result_format(dsp_result_format)
    );

    //
    // Frontend Memory
    // This is a 1 KB memory used for intermediate values and vertex data.
    logic[31:0] ls_mem_write_data;
    logic[31:0] ls_mem_read_data;
    logic[7:0]  ls_mem_address;
    frontend_memory memory(
        .clk(clk),

        .ls_valid(ls_mem_valid),
        .ls_address(ls_mem_address),
        .ls_wren(ls_mem_wren),
        .ls_read_data(ls_mem_read_data),
        .ls_write_data(ls_mem_write_data),

        .debug_mem_valid(debug_mem_valid),
        .debug_mem_addr(debug_mem_addr),
        .debug_mem_wren(debug_mem_wren),
        .debug_mem_write_data(debug_mem_write_data),
        .debug_mem_read_data(debug_mem_read_data)
    );

    // ByteSwap
    // From memory to register page, we need to decode little endian data
    logic[31:0] ls_mem_read_data_bs;
    logic[31:0] ls_mem_write_data_bs;
    always_comb begin
        ls_mem_read_data_bs[31:24] = ls_mem_read_data[7:0];
        ls_mem_read_data_bs[23:16] = ls_mem_read_data[15:8];
        ls_mem_read_data_bs[15:8] = ls_mem_read_data[23:16];
        ls_mem_read_data_bs[7:0] = ls_mem_read_data[31:24];

        ls_mem_write_data[31:24] = ls_mem_write_data_bs[7:0];
        ls_mem_write_data[23:16] = ls_mem_write_data_bs[15:8];
        ls_mem_write_data[15:8] = ls_mem_write_data_bs[23:16];
        ls_mem_write_data[7:0] = ls_mem_write_data_bs[31:24];
    end

    //
    // Bus Routing
    always_comb begin
        // Writes to memory come from the DSP
        // Reads from memory got to the register page
        ls_mem_write_data_bs = dsp_result;

        // Normal LS Load
        ls_reg_write_data_p = ls_load_result_p ? ls_load_result_value_p : ls_mem_read_data_bs;
        ls_mem_address = ls_address;
    end


endmodule
