`timescale 1ns/1ps
`default_nettype none

/* verilator lint_off UNUSEDSIGNAL */

// ============================================================
// SB_MAC16 — iCE40 16x16 MAC / DSP block simulation model
// ============================================================

module SB_MAC16 #(

    //
    // Operational Mode
    //
    parameter MODE_8x8                 = 0,     // Select 8 x 8 Multiplier Mode (Power Saving): 0: Not Selected, 1: Selected
    parameter A_SIGNED                 = 0,     // Input A Sign: 0: Input A is unsigned 1: Input A is signed
    parameter B_SIGNED                 = 0,     // Input B Sign: 0: Input B is unsigned 1: Input B is signed

    //
    // Input Registers
    //
    parameter A_REG                    = 0,     // Input A Register Control: 0: Not registered 1: Registered
    parameter B_REG                    = 0,     // Input B Register Control: 0: Not registered 1: Registered
    parameter C_REG                    = 0,     // Input C Register Control: 0: Not registered 1: Registered
    parameter D_REG                    = 0,     // Input D Register Control: 0: Not registered 1: Registered

    //
    // Pipeline / Multiplier Registers
    //
    parameter TOP_8x8_MULT_REG         = 0,     // Top 8 x 8 Multiplier Output Register Control (Pipeline Register for MAC): 0: Not registered, 1: Registered
    parameter BOT_8x8_MULT_REG         = 0,     // Bottom 8 x 8 Multiplier Output Register Control (Pipeline Register for MAC): 0: Not registered, 1: Registered
    parameter PIPELINE_16X16_MULT_REG1 = 0,     // 16 x 16 Multiplier Pipeline Register Control: 0: Not registered 1: Registered
    parameter PIPELINE_16x16_MULT_REG2 = 0,     // 16 x 16 Multiplier Output Register Control (Pipeline register for MAC): 0: Not registered, 1: Registered

    //
    // Top Adder/Subtractor
    //
    parameter TOPOUTPUT_SELECT         = 2'b00, // Top Output Select: 00: Adder/Subtractor, not registered, 01: Adder/Subtractor, registered, 10: 8 x 8 Multiplier, 11: 16 x 16 Multiplier
    parameter TOPADDSUB_LOWERINPUT     = 2'b00, // Input X of upper Adder/Subtractor: 00: Input A, 01: 8 x 8 Multiplier Output at Top, 10: 16 x 16 Multiplier upper 16-bit Outputs, 11: Sign extension from Z15 (lower Adder/Subtractor)
    parameter TOPADDSUB_UPPERINPUT     = 0,     // Input W of upper Adder/Subtractor: 0: Output of Adder/Subtractor Output Register (Accumulation Function), 1: Input C
    parameter TOPADDSUB_CARRYSELECT    = 2'b00, // Carry Input Select, Top Adder/Subtractor: 00: Constant 0, 01: Constant 1, 10: Cascade ACCUMOUT from lower Adder/Subtractor, 11: Cascade CO from lower Adder/Subtractor

    //
    // Bottom Adder/Subtractor
    //
    parameter BOTOUTPUT_SELECT         = 2'b00, // Bottom Output Select: 00: Adder/Subtractor, not registered, 01: Adder/Subtractor, registered, 10: 8 x 8 Multiplier, 11: 16 x 16 Multiplier
    parameter BOTADDSUB_LOWERINPUT     = 2'b00, // Input Z of lower Adder/Subtractor: 00: Input B, 01: 8 x 8 Multiplier Output at Bottom, 10: 16 x 16 Multiplier lower 16-bit Outputs, 11: Sign extension from SIGNEXTIN
    parameter BOTADDSUB_UPPERINPUT     = 0,     // Input Y of lower Adder/Subtractor: 0: Output of Adder/Subtractor Output Register (Accumulation Function), 1: Input D
    parameter BOTADDSUB_CARRYSELECT    = 2'b00, // Carry Input Select, Bottom Adder/Subtractor: 00: Constant 0, 01: Constant 1, 10: Cascade ACCUMOUT from lower DSP block, 11: Cascade CO from lower DSP block

    //
    // Clock
    //
    parameter NEG_TRIGGER              = 0      // Input Clock Polarity: 0: Rising edge, 1: Falling edge

)(
    //
    // Clock & Enable
    //
    input  logic       CLK,         // Clock Input. Applies to all clocked elements.
    input  logic       CE,          // Clock Enable Input. Applies to all clocked elements.

    //
    // Data Inputs
    //
    input  logic[15:0] A,           // Input A
    input  logic[15:0] B,           // Input B
    input  logic[15:0] C,           // Input C
    input  logic[15:0] D,           // Input D

    //
    // Input Register Hold Controls
    //
    input  logic       AHOLD,       // Register A Hold Input. Control data flow input Register A. 0: Load, 1: Hold
    input  logic       BHOLD,       // Register B Hold Input. Control data flow input Register B. 0: Load, 1: Hold
    input  logic       CHOLD,       // Register C Hold Input. Control data flow input Register C. 0: Load, 1: Hold
    input  logic       DHOLD,       // Register D Hold Input. Control data flow input Register D. 0: Load, 1: Hold

    //
    // Top Accumulator Controls
    //
    input  logic       IRSTTOP,     // Reset Input to Registers A and C. Also resets upper 8 x 8 Multiplier Output Register (8 x 8 MAC Pipeline Register). It is an active HIGH reset whose deassertion should be synchronized with the clock. 0: Not Reset 1: Reset
    input  logic       ORSTTOP,     // Reset Input to top Accumulator Register (for Adder/Subtractor, Accumulator, and MAC functions). It is an active HIGH reset whose deassertion should be synchronized with the clock. 0: Not Reset 1: Reset
    input  logic       OLOADTOP,    // Load Control Input to top Accumulator Register (initialize on MAC function) 0: Not Load, 1: Load data from Register/Input C
    input  logic       ADDSUBTOP,   // Add/Subtract Control Input to top Accumulator 0: Add, 1: Subtract
    input  logic       OHOLDTOP,    // Top Accumulator Output Register Hold Input. Control data flow into the register. 0: Load, 1: Hold

    //
    // Bottom Accumulator Controls
    //
    input  logic       IRSTBOT,     // Reset Input to Registers B and D. Also resets lower 8 x 8 Multiplier Output Register (8 x 8 MAC Pipeline Register) and the 16 x 16 Multiplier Output Register (16 x 16 MAC Pipeline Register). It is an active HIGH reset whose deassertion should be synchronized with the clock. 0: Not Reset, 1: Reset
    input  logic       ORSTBOT,     // Reset Input to bottom Accumulator Register (for Adder/Subtractor, Accumulator, and MAC functions). It is an active HIGH reset whose deassertion should be synchronized with the clock. 0: Not Reset, 1: Reset
    input  logic       OLOADBOT,    // Load Control Input to bottom Accumulator Register (initialize on MAC function) 0: Not load, 1: Load data from Register/Input D
    input  logic       ADDSUBBOT,   // Add/Subtract Control Input to bottom Accumulator 0: Add, 1: Subtract
    input  logic       OHOLDBOT,    // Bottom Accumulator Output Register Hold Input. Control data flow into the register. 0: Load, 1: Hold

    //
    // Output
    //
    output logic[31:0] O,      // Output

    //
    // Cascade Ports
    //
    input  logic       CI,          // Cascaded Add/Sub Carry Input from previous DSP block
    output logic       CO,          // Cascaded Add/Sub Carry Output to next DSP block
    input  logic       ACCUMCI,     // Cascaded Accumulator Carry Input from previous DSP block
    output logic       ACCUMCO,     // Cascaded Accumulator Carry Output to next DSP block
    input  logic       SIGNEXTIN,   // Sign Extension Input from previous DSP block
    output logic       SIGNEXTOUT   // Sign Extension Output to next DSP block
);

    // --------------------------------------------------------
    // Clock Edge Select
    // --------------------------------------------------------

    logic clk_i;
    assign clk_i = NEG_TRIGGER ? ~CLK : CLK;


    // --------------------------------------------------------
    // Input Registers
    // IRSTTOP resets A and C; IRSTBOT resets B and D.
    // --------------------------------------------------------

    logic [15:0] A_i, B_i, C_i, D_i;

    generate

        if (A_REG) begin : gen_a_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTTOP)      A_i <= '0;
                else if (CE && !AHOLD) A_i <= A;
            end
        end else begin : gen_a_passthrough
            assign A_i = A;
        end

        if (B_REG) begin : gen_b_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTBOT)      B_i <= '0;
                else if (CE && !BHOLD) B_i <= B;
            end
        end else begin : gen_b_passthrough
            assign B_i = B;
        end

        if (C_REG) begin : gen_c_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTTOP)      C_i <= '0;
                else if (CE && !CHOLD) C_i <= C;
            end
        end else begin : gen_c_passthrough
            assign C_i = C;
        end

        if (D_REG) begin : gen_d_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTBOT)      D_i <= '0;
                else if (CE && !DHOLD) D_i <= D;
            end
        end else begin : gen_d_passthrough
            assign D_i = D;
        end

    endgenerate


    // --------------------------------------------------------
    // 8x8 Multipliers
    //
    // 16x16 mode: four partial products combined positionally.
    //   Low bytes are always unsigned magnitude in the word decomposition.
    //   Only high bytes carry the sign of the full 16-bit operand.
    //   Each pp is sign-extended per its contributing operands' signedness.
    //
    // 8x8 mode: two independent products concatenated: {pp_hh, pp_ll}.
    //   Both bytes are independent operands; sign extends from each byte's MSB.
    //   pp_lh and pp_hl pipeline registers are held (power saving).
    //
    // All operands extended to 17 bits before multiplying — no 'signed'
    // qualifier used anywhere. Sign extension is explicit via ternary on MSB.
    // --------------------------------------------------------

    logic [16:0] A_hi_ext, B_hi_ext, A_lo_ext, B_lo_ext;

    // High bytes: sign-extend if A_SIGNED / B_SIGNED (MSB of full 16-bit operand)
    assign A_hi_ext = (A_SIGNED && A_i[15]) ? {9'h1FF, A_i[15:8]} : {9'h000, A_i[15:8]};
    assign B_hi_ext = (B_SIGNED && B_i[15]) ? {9'h1FF, B_i[15:8]} : {9'h000, B_i[15:8]};

    // Low bytes: independent signed operands in 8x8; unsigned magnitude in 16x16
    assign A_lo_ext = (MODE_8x8 && A_SIGNED && A_i[7]) ? {9'h1FF, A_i[7:0]} : {9'h000, A_i[7:0]};
    assign B_lo_ext = (MODE_8x8 && B_SIGNED && B_i[7]) ? {9'h1FF, B_i[7:0]} : {9'h000, B_i[7:0]};

    logic [33:0] pp_ll_full, pp_lh_full, pp_hl_full, pp_hh_full;

    assign pp_ll_full = A_lo_ext * B_lo_ext;
    assign pp_lh_full = A_lo_ext * B_hi_ext;
    assign pp_hl_full = A_hi_ext * B_lo_ext;
    assign pp_hh_full = A_hi_ext * B_hi_ext;

    logic [15:0] pp_ll, pp_lh, pp_hl, pp_hh;

    assign pp_ll = pp_ll_full[15:0];
    assign pp_lh = pp_lh_full[15:0];
    assign pp_hl = pp_hl_full[15:0];
    assign pp_hh = pp_hh_full[15:0];


    // --------------------------------------------------------
    // Multiplier Pipeline Registers
    //
    // TOP_8x8_MULT_REG    : registers pp_hh; pp_hl passthrough when not
    //                       using PIPELINE_16X16_MULT_REG1.
    // BOT_8x8_MULT_REG    : registers pp_ll; pp_lh passthrough when not
    //                       using PIPELINE_16X16_MULT_REG1.
    // PIPELINE_16X16_MULT_REG1 : registers pp_hl and pp_lh (cross terms).
    //                       In MODE_8x8 the hold condition freezes these
    //                       registers (cross terms unused in 8x8).
    //
    // Note: TOP/BOT_8x8_MULT_REG and PIPELINE_16X16_MULT_REG1 are mutually
    // exclusive paths for pp_hl and pp_lh. Enable only one at a time.
    // --------------------------------------------------------

    logic [15:0] pp_hh_p, pp_hl_p, pp_ll_p, pp_lh_p;

    generate

        if (TOP_8x8_MULT_REG) begin : gen_top_8x8_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTTOP) begin pp_hh_p <= '0; pp_hl_p <= '0; end
                else if (CE)      begin pp_hh_p <= pp_hh; pp_hl_p <= pp_hl; end
            end
        end else begin : gen_top_8x8_passthrough
            assign pp_hh_p = pp_hh;
        end

        if (BOT_8x8_MULT_REG) begin : gen_bot_8x8_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTBOT) begin pp_ll_p <= '0; pp_lh_p <= '0; end
                else if (CE)      begin pp_ll_p <= pp_ll; pp_lh_p <= pp_lh; end
            end
        end else begin : gen_bot_8x8_passthrough
            assign pp_ll_p = pp_ll;
        end

        // Cross-term pipeline: only active in 16x16 mode.
        // MODE_8x8 holds these registers, freezing the cross terms.
        if (PIPELINE_16X16_MULT_REG1) begin : gen_16x16_pipe1_reg
            always_ff @(posedge clk_i) begin
                if      (IRSTBOT)         begin pp_lh_p <= '0; pp_hl_p <= '0; end
                else if (CE && !MODE_8x8) begin pp_lh_p <= pp_lh; pp_hl_p <= pp_hl; end
            end
        end else begin : gen_16x16_pipe1_passthrough
            assign pp_lh_p = pp_lh;
            assign pp_hl_p = pp_hl;
        end

    endgenerate


    // --------------------------------------------------------
    // Partial Product Accumulation -> 32-bit multiplier result
    //
    // 8x8 mode  : {pp_hh_p, pp_ll_p} concatenation, no overlap.
    // 16x16 mode: signed positional sum. Each pp sign-extended to 32 bits
    //             according to which operands were signed.
    //             pp_ll is never signed (both low bytes unsigned in 16x16).
    // --------------------------------------------------------

    logic [31:0] pp_hh_32, pp_hl_32, pp_lh_32, pp_ll_32;

    assign pp_hh_32 = ((A_SIGNED || B_SIGNED) && pp_hh_p[15]) ? {16'hFFFF, pp_hh_p} : {16'h0000, pp_hh_p};
    assign pp_hl_32 = (A_SIGNED               && pp_hl_p[15]) ? {16'hFFFF, pp_hl_p} : {16'h0000, pp_hl_p};
    assign pp_lh_32 = (B_SIGNED               && pp_lh_p[15]) ? {16'hFFFF, pp_lh_p} : {16'h0000, pp_lh_p};
    assign pp_ll_32 =                                            {16'h0000, pp_ll_p};

    logic [31:0] mult32;

    generate
        if (MODE_8x8) begin : gen_mult32_8x8
            assign mult32 = {pp_hh_p, pp_ll_p};
        end else begin : gen_mult32_16x16
            assign mult32 = (pp_hh_32 << 16)
                          + (pp_hl_32 <<  8)
                          + (pp_lh_32 <<  8)
                          +  pp_ll_32;
        end
    endgenerate


    // --------------------------------------------------------
    // PIPELINE_16x16_MULT_REG2
    // Optional register at the exit of the multiplier datapath,
    // just before the adder/subtractor muxes consume it.
    // In MODE_8x8 this stage is bypassed; the lower 16 bits of mult32
    // feed BOTADDSUB_LOWERINPUT directly without passing through.
    // --------------------------------------------------------

    logic [31:0] mult32_p2;

    generate
        if (PIPELINE_16x16_MULT_REG2) begin : gen_mult_pipe2
            always_ff @(posedge clk_i) begin
                if      (IRSTBOT)         mult32_p2 <= '0;
                else if (CE && !MODE_8x8) mult32_p2 <= mult32;
            end
        end else begin : gen_mult_pipe2_passthrough
            assign mult32_p2 = mult32;
        end
    endgenerate


    // --------------------------------------------------------
    // Accumulator slices
    //
    // Bottom slice:
    //   X mux (BOTADDSUB_LOWERINPUT):
    //     00  B_i
    //     01  pp_ll_p (8x8 lower product)
    //     10  mult32_p2[15:0]  (16x16 lower half; bypasses REG2 in 8x8 mode)
    //     11  {16{SIGNEXTIN}}
    //   W mux (BOTADDSUB_UPPERINPUT):
    //     0   bot_acc_out (accumulate)
    //     1   D_i
    //   Carry-in (BOTADDSUB_CARRYSELECT):
    //     00  0
    //     01  1
    //     10  ACCUMCI  (cascade from previous DSP block)
    //     11  CI       (cascade from previous DSP block)
    //
    // Top slice:
    //   X mux (TOPADDSUB_LOWERINPUT):
    //     00  A_i
    //     01  pp_hh_p (8x8 upper product)
    //     10  mult32_p2[31:16]  (16x16 upper half)
    //     11  {16{bot_SIGNEXTOUT}}  (sign extension from bottom adder MSB)
    //   W mux (TOPADDSUB_UPPERINPUT):
    //     0   top_acc_out (accumulate)
    //     1   C_i
    //   Carry-in (TOPADDSUB_CARRYSELECT):
    //     00  0
    //     01  1
    //     10  bot_ACCUMCO  (raw carry from bottom slice, for 32-bit chain)
    //     11  bot_CO       (borrow-sense carry from bottom slice)
    //
    // CO and ACCUMCO at the module boundary come from the TOP slice.
    // --------------------------------------------------------

    logic [15:0] bot_acc_out, bot_adder_out;
    logic        bot_CO, bot_ACCUMCO, bot_SIGNEXTOUT;
    logic [15:0] bot_OUTPUT_16;

    logic [15:0] top_acc_out, top_adder_out;
    logic        top_CO, top_ACCUMCO, top_SIGNEXTOUT;
    logic [15:0] top_OUTPUT_16;

    sb_mac16_acc #(
        .ADDSUB_LOWERINPUT  (BOTADDSUB_LOWERINPUT),
        .ADDSUB_UPPERINPUT  (BOTADDSUB_UPPERINPUT),
        .ADDSUB_CARRYSELECT (BOTADDSUB_CARRYSELECT),
        .OUTPUT_SELECT      (BOTOUTPUT_SELECT)
    ) acc_bot (
        .clk_i        (clk_i),
        .CE           (CE),
        .ORST         (ORSTBOT),
        .OLOAD        (OLOADBOT),
        .ADDSUB       (ADDSUBBOT),
        .OHOLD        (OHOLDBOT),
        .PRELOAD      (D_i),
        // Lower input mux sources
        .in_A         (B_i),
        .in_8x8       (pp_ll_p),
        .in_mult16    (mult32_p2[15:0]),
        .in_signext   (SIGNEXTIN),
        // Carry-in options 2'b10 / 2'b11 come from cascade ports on the bottom slice
        .lower_ACCUMCO (ACCUMCI),
        .lower_CO      (CI),
        // Outputs
        .acc_out      (bot_acc_out),
        .adder_out    (bot_adder_out),
        .CO           (bot_CO),
        .ACCUMCO      (bot_ACCUMCO),
        .SIGNEXTOUT   (bot_SIGNEXTOUT),
        .OUTPUT_16    (bot_OUTPUT_16)
    );

    sb_mac16_acc #(
        .ADDSUB_LOWERINPUT  (TOPADDSUB_LOWERINPUT),
        .ADDSUB_UPPERINPUT  (TOPADDSUB_UPPERINPUT),
        .ADDSUB_CARRYSELECT (TOPADDSUB_CARRYSELECT),
        .OUTPUT_SELECT      (TOPOUTPUT_SELECT)
    ) acc_top (
        .clk_i        (clk_i),
        .CE           (CE),
        .ORST         (ORSTTOP),
        .OLOAD        (OLOADTOP),
        .ADDSUB       (ADDSUBTOP),
        .OHOLD        (OHOLDTOP),
        .PRELOAD      (C_i),
        // Lower input mux sources
        .in_A         (A_i),
        .in_8x8       (pp_hh_p),
        .in_mult16    (mult32_p2[31:16]),
        .in_signext   (bot_SIGNEXTOUT), // sign extension: MSB of bottom adder output
        // Carry-in options 2'b10 / 2'b11 come from bottom slice outputs
        .lower_ACCUMCO (bot_ACCUMCO),
        .lower_CO      (bot_CO),
        // Outputs
        .acc_out      (top_acc_out),
        .adder_out    (top_adder_out),
        .CO           (top_CO),
        .ACCUMCO      (top_ACCUMCO),
        .SIGNEXTOUT   (top_SIGNEXTOUT),
        .OUTPUT_16    (top_OUTPUT_16)
    );

    // --------------------------------------------------------
    // Module-level outputs
    // --------------------------------------------------------

    assign O         = {top_OUTPUT_16, bot_OUTPUT_16};
    assign CO        = top_CO;
    assign ACCUMCO   = top_ACCUMCO;
    assign SIGNEXTOUT = top_SIGNEXTOUT;

endmodule

/* verilator lint_on UNUSEDSIGNAL */
