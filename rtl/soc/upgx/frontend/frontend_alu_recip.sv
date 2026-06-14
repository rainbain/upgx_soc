`timescale 1ns/1ps
`default_nettype none

module frontend_alu_recip (
    input  logic        clk,

    input  logic [31:0] input_value,
    input  logic        input_fmt,   // 0: 32-bit int,  1: Q16.16
    input  logic        input_valid,

    output logic [31:0] reciprocal
);

    logic [4:0]  counter;      // counts down from 16
    logic [31:0] quotient;
    logic [32:0] remainder;
    logic [31:0] denominator;

    // -----------------------------------------------------------------------
    // Stage A — trial subtraction on current remainder
    // -----------------------------------------------------------------------
    logic [32:0] diff_a;
    logic        bit_a;

    // -----------------------------------------------------------------------
    // Stage B — trial subtraction on the stage-A remainder, shifted left 1
    //           (the shift is free — it is purely wiring)
    // -----------------------------------------------------------------------
    logic [32:0] rem_a;      // stage-A remainder shifted left 1
    logic [32:0] diff_b;
    logic        bit_b;

    // -----------------------------------------------------------------------
    // Prepare next-cycle remainder: stage-B result shifted left 1
    // -----------------------------------------------------------------------
    logic [32:0] next_rem;

    always_comb begin
        diff_a = remainder - {1'b0, denominator};
        bit_a  = remainder >= {1'b0, denominator};

        rem_a  = (bit_a ? diff_a : remainder) << 1;
        diff_b = rem_a - {1'b0, denominator};
        bit_b  = rem_a >= {1'b0, denominator};

        next_rem   = (bit_b ? diff_b : rem_a) << 1;
        reciprocal = quotient;
    end

    // -----------------------------------------------------------------------
    // Sequential core
    // -----------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (input_valid) begin
            counter     <= 5'd16;
            quotient    <= 32'd0;
            remainder   <= input_fmt ? 33'h2_0000 : 33'h2;
            denominator <= input_value;
        end else if (counter > 0) begin
            counter   <= counter - 5'd1;
            remainder <= next_rem;
            quotient  <= {quotient[29:0], bit_a, bit_b};
        end
    end

endmodule
