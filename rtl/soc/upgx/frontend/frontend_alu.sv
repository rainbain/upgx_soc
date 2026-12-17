`timescale 1ns/1ps
`default_nettype none

module frontend_alu(
    input wire        clk,

    input logic[15:0] input_a,
    input logic[31:0] input_b,
    input logic       input_valid,
    input logic       accumulator_clear,
    input logic[2:0]  opcode,

    output logic[31:0] result,
    input  logic[1:0]  result_format
);

    // Opcode Decoding
    logic opcode_multiply;
    logic opcode_multiply_unsigned;
    logic opcode_multiply_preload_a;
    logic opcode_multiply_preload_b;
    logic opcode_recip_s1616;
    logic opcode_recip_s32;
    logic opcode_minmax;

    always_comb begin
        opcode_multiply           = opcode == 3'b001;
        opcode_multiply_unsigned  = opcode == 3'b010;
        opcode_multiply_preload_a = opcode == 3'b011;
        opcode_multiply_preload_b = opcode == 3'b100;
        opcode_recip_s1616        = opcode == 3'b101;
        opcode_recip_s32          = opcode == 3'b110;
        opcode_minmax             = opcode == 3'b111;
    end

    // Pipeline
    // 0: decomposed multiplication
    // 1: sum of decomposed multiplication
    // 2: Accumulation

    // High multiplier, just a raw multiplier.
    // input_a * input_b[31:16];
    logic[31:0] mulhi_out;
    logic       mulhi_cout;
    logic       mulhi_accout;
    logic       mulhi_signextout;

    SB_MAC16 #(
        .A_SIGNED(1),
        .B_SIGNED(1),

        .A_REG(0),
        .B_REG(0),
        .C_REG(0), // Unused input
        .D_REG(0), // Unused input

        .PIPELINE_16x16_MULT_REG2(1),

        .TOPOUTPUT_SELECT(2'b11), // Bypass accumulator, pass through multiplier
        .BOTOUTPUT_SELECT(2'b11) // Bypass accumulator, pass through multiplier
    ) mulhi(
        .CLK(clk),
        .CE(1'b1),

        .A(input_a),
        .B(input_b[31:16]),
        .C(16'b0),
        .D(16'b0),

        .AHOLD(1'b0),
        .BHOLD(1'b0),
        .CHOLD(1'b0),
        .DHOLD(1'b0),

        .IRSTTOP(1'b0),
        .ORSTTOP(1'b0),
        .OLOADTOP(1'b0),
        .ADDSUBTOP(1'b0),
        .OHOLDTOP(1'b0),

        .IRSTBOT(1'b0),
        .ORSTBOT(1'b0),
        .OLOADBOT(1'b0),
        .ADDSUBBOT(1'b0),
        .OHOLDBOT(1'b0),

        .O(mulhi_out),
        
        .CI(1'b0),
        .CO(mulhi_cout),
        .ACCUMCI(1'b0),
        .ACCUMCO(mulhi_accout),
        .SIGNEXTIN(1'b0),
        .SIGNEXTOUT(mulhi_signextout)
    );

    // Low multiplier, multipler + lower adder
    // input_a * input_b[15:0] + (mulhi_out << 16);
    logic[31:0] mullo_out;
    logic       mullo_cout;
    logic       mullo_accout;
    logic       mullo_signextout;
    SB_MAC16 #(
        .A_SIGNED(1),
        .B_SIGNED(0),

        .A_REG(0),
        .B_REG(0),
        .C_REG(0), // Pipeline register inside of upper multiplier
        .D_REG(0), // Unused Input

        .PIPELINE_16x16_MULT_REG2(1),

        .TOPOUTPUT_SELECT(2'b11), // Bypass accumulator, pass through multiplier
        .BOTOUTPUT_SELECT(2'b11) // Bypass accumulator, pass through multiplier
    ) mullo(
        .CLK(clk),
        .CE(1'b1),

        .A(input_a),
        .B(input_b[15:0]), // Act as unsigned by introing a zero.
        .C(16'b0),
        .D(16'b0),

        .AHOLD(1'b0),
        .BHOLD(1'b0),
        .CHOLD(1'b0),
        .DHOLD(1'b0),

        .IRSTTOP(1'b0),
        .ORSTTOP(1'b0),
        .OLOADTOP(1'b0),
        .ADDSUBTOP(1'b0),
        .OHOLDTOP(1'b0),

        .IRSTBOT(1'b0),
        .ORSTBOT(1'b0),
        .OLOADBOT(1'b0),
        .ADDSUBBOT(1'b0),
        .OHOLDBOT(1'b0),

        .O(mullo_out),
        
        .CI(1'b0),
        .CO(mullo_cout),
        .ACCUMCI(1'b0),
        .ACCUMCO(mullo_accout),
        .SIGNEXTIN(1'b0),
        .SIGNEXTOUT(mullo_signextout) // You can't route this, its internal only
    );
    // Upper addition carry chain
    logic[31:0] mullo_out_upper;
    logic[47:0] mul_out;

    always_comb begin
        mullo_out_upper = mulhi_out + {{16{mullo_out[31]}}, mullo_out[31:16]};
    end

    always_ff @(posedge clk) begin
        mul_out <= {mullo_out_upper, mullo_out[15:0]};
    end

    // Generate valid signal and pipeline
    logic       valid_p;
    logic       accumulator_clear_p;
    logic[31:0] preloader_p;
    logic       preloader_valid_p;

    logic valid_pp;
    logic accumulator_clear_pp;
    logic[31:0] preloader_pp;
    logic       preloader_valid_pp;
    always_ff @(posedge clk) begin
        valid_p <= input_valid && (opcode_multiply || opcode_multiply_unsigned || opcode_multiply_preload_a || opcode_multiply_preload_b);
        accumulator_clear_p <= accumulator_clear;
        preloader_p <= ((input_a[15] || opcode_multiply_preload_b) ? input_b : 32'b0);
        preloader_valid_p <= opcode_multiply_unsigned || opcode_multiply_preload_a || opcode_multiply_preload_b;

        valid_pp <= valid_p;
        accumulator_clear_pp <= accumulator_clear_p;
        preloader_pp <= preloader_p;
        preloader_valid_pp <= preloader_valid_p;
    end

    //
    // 48 bit Accumulator
    logic[47:0] accumulator;
    logic[31:0] recipricol;
    logic[31:0] special_value;

    logic result_tap_select;
    logic[31:0] result_tapped;

    logic result_recipricol_select;

    always_comb begin
        result_tap_select        = result_format[0];
        result_recipricol_select = result_format[1];

        result_tapped = result_tap_select ? accumulator[47:16] : accumulator[31:0];
        result = result_recipricol_select ? (result_tap_select ? special_value : recipricol) : result_tapped;
    end

    always_ff @(posedge clk) begin
        if(valid_pp) begin
            if(accumulator_clear_pp) begin
                accumulator <= mul_out;
            end else if(preloader_valid_pp) begin
                accumulator <= {preloader_pp, 16'b0} + mul_out;
            end else begin
                accumulator <= accumulator + mul_out;
            end
        end
    end



    //
    // We also run the reciprocal LUT index engine
    frontend_alu_recip recip(
        .clk(clk),

        .input_value(input_b),
        .input_fmt(opcode_recip_s1616),
        .input_valid((opcode_recip_s1616 || opcode_recip_s32) && input_valid),

        .reciprocal(recipricol)
    );

    //
    // Special Instructions
    frontend_alu_special special(
        .clk(clk),

        .input_value(input_b),
        
        .output_value(special_value),

        .cmd_minmax_valid(opcode_minmax),
        .cmd_clear_enable(accumulator_clear)
    );

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{mullo_cout, mulhi_cout, mulhi_accout, mulhi_signextout, mullo_accout, mullo_signextout};
endmodule
