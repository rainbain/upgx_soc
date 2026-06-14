`timescale 1ns/1ps
`default_nettype none

/* verilator lint_off UNUSEDLOOP */

module frontend_top_tb;
    // Set RNG Seed
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end

    logic       clk;
    logic       rst_n;

    logic       perf_valid;
    logic       perf_ready;
    logic[7:0]  perf_address;
    logic       perf_wren;
    logic[15:0] perf_write_data;

    logic       perf_rsp_valid;
    logic[15:0] perf_rsp_data;

    frontend_top dut(
        .clk(clk),
        .rst_n(rst_n),

        .perf_valid(perf_valid),
        .perf_ready(perf_ready),
        .perf_address(perf_address),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data)
    );

    // -----------------------------------------------------------------------
    // Task: perf_write
    // Write a 16-bit value to an 8-bit register address.
    // -----------------------------------------------------------------------
    task perf_write(input logic [7:0] addr, input logic [15:0] data);
        // Drive request
        perf_valid      = 1'b1;
        perf_wren       = 1'b1;
        perf_address    = addr;
        perf_write_data = data;

        // Wait for slave to accept
        @(posedge clk);
        while (!perf_ready) @(posedge clk);

        // Deassert
        perf_valid      = 1'b0;
        perf_wren       = 1'b0;
        perf_write_data = '0;
    endtask

    // -----------------------------------------------------------------------
    // Task: perf_read
    // Read a 16-bit value from an 8-bit register address.
    // -----------------------------------------------------------------------
    task perf_read(input logic [7:0] addr, output logic [15:0] data);
        // Drive request
        perf_valid   <= 1'b1;
        perf_wren    <= 1'b0;
        perf_address <= addr;

        // Wait for slave to accept
        @(posedge clk);
        while (!perf_ready) @(posedge clk);

        // Deassert request
        perf_valid <= 1'b0;

        // Wait for response
        @(posedge clk);
        while (!perf_rsp_valid) @(posedge clk);

        data = perf_rsp_data;
    endtask

    initial begin
        // Dump
        $dumpfile("simulation.vcd");
        $dumpvars(0, frontend_alu_tb);

        // Initialise CPU-side inputs
        perf_valid = 1'b0;

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // Turn it on
        perf_write(8'h00, 16'h0001);

        // Give it some time
        repeat (200) @(posedge clk);

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end
endmodule
