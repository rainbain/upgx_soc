`timescale 1ns/1ps
`default_nettype none

/* Decodes Instructions of the following formats
 *
 * Each 16-bit instruction word is split into two concurrent 8-bit operations:
 *   [DSP byte | LS byte]
 * Both halves execute simultaneously each cycle.
 *
 *
 * DSP Instruction Format
 * OOOCAABB
 * ||||||++- BB: Matrix input. 32 bit. G0, G1, G2, G3
 * ||||++--- AA: Vector input. 16 bit. X, Y, Z, W
 * |||+----- C:  Clear Accumulator
 * +++------ OOO: Operation
 *
 * DSP Opcodes:
 * NOP,         No Operation,              0b000
 * MUL,         Multiply (clear),          0b001, R  = A * B
 * MULU,        Multiply Unsigned,         0b010, R  = A * B (unsigned)
 * MULPREA,     Multiply Preload A,        0b011, R  = A * B + (A << 31)
 * MULPREB,     Multiply Preload B,        0b100, R  = A * B + (B << 16)
 * RECIPIDXS1616, Reciprocal S16:16,       0b101, I  = 1 / B
 * RECIPIDXS32,   Reciprocal S32,          0b110, I  = 1 / B
 *
 *
 * Load/Store Instruction Formats
 *
 * FMT0  OOOAAARR
 *       ||||||++-- RR:  Register (matrix or vector)
 *       |||+++---- AAA: Address (3-bit immediate)
 *       +++------- OOO: Opcode
 *
 * FMT1  OOOAAAAA
 *       |||+++++-- AAAAA: Address (5-bit immediate)
 *       +++------- OOO:   Opcode
 *
 * FMT2  OOOAAAFF
 *       ||||||++-- FF:  Store format
 *       |||+++---- AAA: Address (3-bit immediate)
 *       +++------- OOO: Opcode
 *
 * FMT3  OOOFFFRR
 *       ||||||++-- RR:  Register
 *       |||+++---- FFF: Function
 *       +++------- OOO: Opcode
 *
 * FMT4  OOORRRFF
 *       ||||||++-- RR:  Store format
 *       ||||++---- FFF: Register
 *       +++------- OOO: Opcode
 *
 * Load/Store Opcodes:
 * NOP,  No Operation,            0b000 0b000, FMT3
 * LDM,  Matrix Load,             0b001, FMT0, G[R] = MEM[MTX_BASE | A]
 * LDV,  Vector Load,             0b010, FMT0, V[R] = MEM[VTX_BASE | A]
 * ST,   Store,                   0b011, FMT2, MEM[STORE_BASE | A] = FORMAT(R)
 * SETM, Set Matrix Base,         0b100, FMT1, MTX_BASE   = A
 * SETV, Set Vector Base,         0b101, FMT1, VTX_BASE   = A
 * SETS, Set Store Base,          0b110, FMT1, STORE_BASE = A
 * LDMR, Load Vector With Result, 0b111, 0b0, FMT4, V[R] = FORMAT(R)
 * LDMR, Load Matrix With Result, 0b111, 0b1, FMT4, G[R] = FORMAT(R)
 * 
*/

module frontend_sequencer(
    input wire         clk,
    input wire         rst_n,

    output logic       dsp_valid,
    output logic[2:0]  dsp_opcode,
    output logic       dsp_clear,
    output logic[1:0]  dsp_a_select,
    output logic[1:0]  dsp_b_select,
    output logic[1:0]  dsp_result_format,

    output logic       ls_mem_valid,
    output logic       ls_mem_wren,
    output logic       ls_reg_valid,
    output logic       ls_reg_wren,
    output logic[2:0]  ls_select,
    output logic[7:0]  ls_address,
    output logic       ls_load_result,

    output logic       ls_halted
);
    //
    // Instruction Fetch
    logic[7:0] pc;
    logic[7:0] pc_next;
    logic      halted;

    logic[15:0] instr;

    logic[15:0] microcode[0:255];
    always_ff @(posedge clk) begin
        if(!halted)
            pc <= pc_next;
        instr <= microcode[pc];

        if(!rst_n) begin
            pc <= 0;
        end
    end

    initial begin
        $readmemh("build/frontend.mem", microcode); 
    end

    //
    // DSP Instruction Decoding
    logic[7:0]  dsp_instr;
    always_comb begin
        dsp_instr = instr[15:8];

        dsp_opcode = dsp_instr[7:5];
        dsp_clear = dsp_instr[4];
        dsp_a_select = dsp_instr[3:2];
        dsp_b_select = dsp_instr[1:0];

        dsp_valid = dsp_opcode > 0;
    end

    //
    // Internal Vector and Matrix base addresses
    logic[4:0] base_load_addr;
        
    logic      vector_base_load;
    logic[4:0] vector_base;

    logic      matrix_base_load;
    logic[4:0] matrix_base;

    logic      store_base_load;
    logic[4:0] store_base;

    always_ff @(posedge clk) begin
        if(vector_base_load)
            vector_base <= base_load_addr;
        
        if(matrix_base_load)
            matrix_base <= base_load_addr;
        
        if(store_base_load)
            store_base <= base_load_addr;
    end

    //
    // Load/Store Engine Instruction Decoding
    logic[7:0] ls_instr;

    logic[2:0] ls_opcode;
    logic      ls_opcode_control;
    logic      ls_opcode_ldm;
    logic      ls_opcode_ldv;
    logic      ls_opcode_st;
    logic      ls_opcode_setm;
    logic      ls_opcode_setv;
    logic      ls_opcode_sets;
    logic      ls_opcode_ldmr;

    logic[2:0] fmt3_func;
    logic      ls_opcode_halt;
    always_comb begin
        ls_instr = instr[7:0];

        ls_opcode = ls_instr[7:5];
        ls_opcode_control = ls_opcode == 3'b000;
        ls_opcode_ldm     = ls_opcode == 3'b001;
        ls_opcode_ldv     = ls_opcode == 3'b010;
        ls_opcode_st      = ls_opcode == 3'b011;
        ls_opcode_setm    = ls_opcode == 3'b100;
        ls_opcode_setv    = ls_opcode == 3'b101;
        ls_opcode_sets    = ls_opcode == 3'b110;
        ls_opcode_ldmr    = ls_opcode == 3'b111;

        // Format 3
        fmt3_func = ls_instr[4:2];
        ls_opcode_halt = ls_opcode_control && (fmt3_func == 3'b001);


        // Control Signals
        ls_mem_valid = ls_opcode_ldm | ls_opcode_ldv | ls_opcode_st;

        ls_mem_wren = ls_opcode_st;

        ls_reg_valid = ls_opcode_ldm | ls_opcode_ldv | ls_opcode_ldmr;
        ls_reg_wren = ls_reg_valid;
        ls_select = ls_opcode_ldmr ? {
            ls_instr[4:2]
        } : {
            ls_opcode_ldm, ls_instr[1:0]
        };
        ls_address = ls_opcode_st ? {store_base, ls_instr[4:2]} : {
            (ls_opcode_ldm ? matrix_base : vector_base) + {3'b0, ls_instr[4:3]},
            ls_instr[2:0]
        };

        dsp_result_format = ls_instr[1:0];

        ls_load_result = ls_opcode_ldmr;
        
        base_load_addr = ls_instr[4:0];
        vector_base_load = ls_opcode_setv;
        matrix_base_load = ls_opcode_setm;
        store_base_load = ls_opcode_sets;

        pc_next = pc + 1;

        ls_halted = halted;
    end

    always_ff @(posedge clk) begin
        if (!rst_n)
            halted <= 1'b0;
        else if (ls_opcode_halt)
            halted <= 1'b1;
    end
endmodule
