`timescale 1ns/1ps

module test_adder_tb;

    // DUT signals
    logic        clk;
    logic        rst_n;
    logic        enable;
    logic [7:0]  a;
    logic [7:0]  b;
    logic [7:0]  c;

    // Instantiate DUT
    test_adder dut (
        .clk    (clk),
        .rst_n  (rst_n),
        .enable (enable),
        .a      (a),
        .b      (b),
        .c      (c)
    );

    // Clock generation: 100 MHz (10 ns period)
    initial clk = 0;
    always #5 clk = ~clk;

    // Test sequence
    initial begin
        $display("Starting testbench...");

        // Initialize signals
        rst_n  = 0;
        enable = 0;
        a      = 0;
        b      = 0;

        // Hold reset for a few cycles
        repeat (3) @(posedge clk);
        rst_n = 1;

        // Check reset value
        @(posedge clk);
        assert (c == 0)
            else $error("Reset failed: c = %0d", c);

        // Test 1: enable = 1, simple addition
        enable = 1;
        a = 10;
        b = 5;
        @(posedge clk);

        assert (c == 15)
            else $error("Test1 failed: c = %0d, expected 15", c);

        // Test 2: different values
        a = 20;
        b = 7;
        @(posedge clk);

        assert (c == 27)
            else $error("Test2 failed: c = %0d, expected 27", c);

        // Test 3: enable = 0, value should hold
        enable = 0;
        a = 100;
        b = 100;
        @(posedge clk);

        assert (c == 27)
            else $error("Hold test failed: c changed to %0d", c);

        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, test_adder_tb);
    end

endmodule
