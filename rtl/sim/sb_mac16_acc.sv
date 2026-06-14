`timescale 1ns/1ps
`default_nettype none

// ============================================================
// sb_mac16_acc — one 16-bit adder/subtractor + accumulator register
//
// Instantiated twice inside SB_MAC16 (top and bottom slices).
// All mux selects are elaboration-time parameters; dynamic controls
// (ADDSUB, OLOAD, ORST, OHOLD) are runtime inputs.
// ============================================================
//
// Lower input mux (X), ADDSUB_LOWERINPUT:
//   2'b00  in_A      — A_i (top) or B_i (bottom)
//   2'b01  in_8x8    — pp_hh_pp (top) or pp_ll_pp (bottom)
//   2'b10  in_mult16 — mult32_p2[31:16] (top) or mult32[15:0] (bottom)
//   2'b11  in_signext — {16{bit}} sign extension input
//
// Upper input mux (W), ADDSUB_UPPERINPUT:
//   0  acc_out  — accumulator register feedback (accumulate)
//   1  PRELOAD  — C_i (top) or D_i (bottom)
//
// Carry-in mux, ADDSUB_CARRYSELECT:
//   2'b00  1'b0           — constant 0
//   2'b01  1'b1           — constant 1
//   2'b10  lower_ACCUMCO  — raw carry from adjacent slice (for 32-bit chain)
//   2'b11  lower_CO       — borrow-sense carry from adjacent slice
//
// Subtraction: X is inverted; W + ~X + carry_in.
//   ACCUMCO = raw adder carry_out       (use for arithmetic chaining)
//   CO      = ACCUMCO ^ ADDSUB         (borrow-sense; inverted in subtract)
//
// Output mux, OUTPUT_SELECT:
//   2'b00  adder_out  — adder result, not registered
//   2'b01  acc_out    — adder result, registered (one cycle delayed)
//   2'b10  in_8x8     — 8x8 multiplier slice
//   2'b11  in_mult16  — 16x16 multiplier slice
//
// Accumulator register priority:
//   ORST > (CE ? OLOAD > !OHOLD > hold) : hold
//

module sb_mac16_acc #(
    parameter ADDSUB_LOWERINPUT  = 2'b00,
    parameter ADDSUB_UPPERINPUT  = 0,
    parameter ADDSUB_CARRYSELECT = 2'b00,
    parameter OUTPUT_SELECT      = 2'b00
)(
    input  logic        clk_i,
    input  logic        CE,

    input  logic        ORST,
    input  logic        OLOAD,
    input  logic        ADDSUB,
    input  logic        OHOLD,

    input  logic [15:0] PRELOAD,      // C_i (top slice) or D_i (bottom slice)

    // Lower input mux sources
    input  logic [15:0] in_A,         // 2'b00: A_i or B_i
    input  logic [15:0] in_8x8,       // 2'b01: pp_hh_pp or pp_ll_pp
    input  logic [15:0] in_mult16,    // 2'b10: upper or lower 16 bits of mult32_p2
    input  logic        in_signext,   // 2'b11: bit to replicate across all 16

    // Carry-in mux sources (options 2'b10 and 2'b11)
    input  logic        lower_ACCUMCO,
    input  logic        lower_CO,

    // Outputs
    output logic [15:0] acc_out,
    output logic [15:0] adder_out,
    output logic        CO,
    output logic        ACCUMCO,
    output logic        SIGNEXTOUT,
    output logic [15:0] OUTPUT_16
);

    //
    // Lower input mux (X)
    //
    logic [15:0] X;
    always_comb case (ADDSUB_LOWERINPUT)
        2'b00:   X = in_A;
        2'b01:   X = in_8x8;
        2'b10:   X = in_mult16;
        2'b11:   X = {16{in_signext}};
        default: X = '0;
    endcase

    //
    // Upper input mux (W)
    //
    logic [15:0] W;
    assign W = ADDSUB_UPPERINPUT ? PRELOAD : acc_out;

    //
    // Carry-in mux
    //
    logic carry_in;
    always_comb case (ADDSUB_CARRYSELECT)
        2'b00:   carry_in = 1'b0;
        2'b01:   carry_in = 1'b1;
        2'b10:   carry_in = lower_ACCUMCO;
        2'b11:   carry_in = lower_CO;
        default: carry_in = 1'b0;
    endcase

    //
    // Adder / subtractor
    // Subtract inverts X; the carry-in of 1 completes two's complement.
    //
    logic [15:0] W_eff;
    assign W_eff = ADDSUB ? ~W : W;

    logic [16:0] sum;
    assign sum       = {1'b0, X} + {1'b0, W_eff} + {16'b0, carry_in};
    assign adder_out = sum[15:0];
    assign ACCUMCO   = sum[16];           // raw carry out, used for arithmetic chaining
    assign CO        = ACCUMCO ^ ADDSUB; // borrow-sense: inverted in subtract mode
    assign SIGNEXTOUT = X[15];

    //
    // Accumulator register
    //
    always_ff @(posedge clk_i) begin
        if      (ORST)       acc_out <= '0;
        else if (CE) begin
            if      (OLOAD)  acc_out <= PRELOAD;
            else if (!OHOLD) acc_out <= adder_out;
        end
    end

    //
    // Output mux
    //
    always_comb case (OUTPUT_SELECT)
        2'b00:   OUTPUT_16 = adder_out;
        2'b01:   OUTPUT_16 = acc_out;
        2'b10:   OUTPUT_16 = in_8x8;
        2'b11:   OUTPUT_16 = in_mult16;
        default: OUTPUT_16 = '0;
    endcase

endmodule
