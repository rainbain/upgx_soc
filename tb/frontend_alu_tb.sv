`timescale 1ns/1ps
`default_nettype none

module frontend_alu_tb;
    // Set RNG Seed
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end

    // Construct the module being tested
    logic        clk;

    logic[15:0] input_a;
    logic[31:0] input_b;
    logic       input_valid;
    logic       accumulator_clear;
    logic[2:0]  opcode;

    logic[31:0] result;
    logic[1:0]  result_format;

    logic[7:0] recip_index;
    frontend_alu dut(
        .clk(clk),

        .input_a(input_a),
        .input_b(input_b),
        .input_valid(input_valid),
        .accumulator_clear(accumulator_clear),
        .opcode(opcode),

        .result(result),
        .result_format(result_format),
        
        .recip_index(recip_index)
    );

    // DSP result: 3 FFs from input_valid, gated to only fire for opcodes 001-100
    logic       result_valid;
    logic       input_valid_p;
    logic       input_valid_pp;
    always_ff @(posedge clk) begin
        input_valid_p  <= input_valid  && (opcode != 3'b101);
        input_valid_pp <= input_valid_p;
        result_valid   <= input_valid_pp;
    end

    // Recip result: 2 FFs from input_valid, gated to only fire for opcode 101
    logic       recip_valid;
    logic       recip_valid_p;
    always_ff @(posedge clk) begin
        recip_valid_p <= input_valid && (opcode == 3'b101);
        recip_valid   <= recip_valid_p;
    end

    // -------------------------------------------------------------------------
    // DSP Scoreboard (opcodes 001-100)
    // -------------------------------------------------------------------------
    typedef struct {
        logic[15:0]         a;
        logic[31:0]         b;
        logic signed [47:0] acc_snapshot; // ref_acc after this op settles
    } scoreboard_entry_t;

    localparam SCOREBOARD_DEPTH = 64;

    scoreboard_entry_t scoreboard[0:SCOREBOARD_DEPTH-1];
    int unsigned sb_head;
    int unsigned sb_tail;
    int unsigned sb_count;

    task automatic sb_push(input scoreboard_entry_t entry);
        if(sb_count == SCOREBOARD_DEPTH) begin
            $error("overflow, increase SCOREBOARD_DEPTH");
            $finish;
        end
        scoreboard[sb_tail] = entry;
        sb_tail  = (sb_tail + 1) % SCOREBOARD_DEPTH;
        sb_count = sb_count + 1;
    endtask

    task automatic sb_pop(output scoreboard_entry_t entry);
        if(sb_count == 0) begin
            $error("underflow, rsp_valid with no pending read");
            $finish;
        end
        entry    = scoreboard[sb_head];
        sb_head  = (sb_head + 1) % SCOREBOARD_DEPTH;
        sb_count = sb_count - 1;
    endtask

    // -------------------------------------------------------------------------
    // Recip Scoreboard (opcode 101)
    // -------------------------------------------------------------------------
    typedef struct {
        logic[31:0] b;
        logic[7:0]  expected;
    } recip_entry_t;

    recip_entry_t recip_scoreboard[0:SCOREBOARD_DEPTH-1];
    int unsigned  recip_sb_head;
    int unsigned  recip_sb_tail;
    int unsigned  recip_sb_count;

    task automatic recip_sb_push(input recip_entry_t entry);
        if(recip_sb_count == SCOREBOARD_DEPTH) begin
            $error("recip overflow, increase SCOREBOARD_DEPTH");
            $finish;
        end
        recip_scoreboard[recip_sb_tail] = entry;
        recip_sb_tail  = (recip_sb_tail  + 1) % SCOREBOARD_DEPTH;
        recip_sb_count = recip_sb_count + 1;
    endtask

    task automatic recip_sb_pop(output recip_entry_t entry);
        if(recip_sb_count == 0) begin
            $error("recip underflow, recip_valid with no pending entry");
            $finish;
        end
        entry          = recip_scoreboard[recip_sb_head];
        recip_sb_head  = (recip_sb_head  + 1) % SCOREBOARD_DEPTH;
        recip_sb_count = recip_sb_count - 1;
    endtask

    // -------------------------------------------------------------------------
    // Reference model
    // -------------------------------------------------------------------------

    // DSP accumulator shadow
    logic signed [47:0] ref_acc;

    // Apply result_format to a 48-bit accumulator value, matching DUT comb logic.
    // bit 0: tap — 0=acc[31:0], 1=acc[47:16]
    // bit 1: saturate lower 16 to 0xFFFF when upper 16 > 0
    function automatic logic [31:0] apply_result_format(
        input logic signed [47:0] acc,
        input logic [1:0]         fmt
    );
        logic [31:0] tapped;
        tapped = fmt[0] ? acc[47:16] : acc[31:0];
        if (fmt[1] && tapped[31:16] > 16'h0)
            return {tapped[31:16], 16'hFFFF};
        else
            return tapped;
    endfunction

    // Preloader + accumulator update matching DUT exactly.
    // Returns the new 48-bit accumulator value; caller assigns to ref_acc.
    function automatic logic signed [47:0] ref_acc_update(
        input logic [15:0] a,
        input logic [31:0] b,
        input logic        acc_clr,
        input logic [2:0]  op
    );
        logic opcode_multiply_unsigned;
        logic opcode_multiply_preload_a;
        logic opcode_multiply_preload_b;
        logic signed [47:0] mul_out;
        logic [31:0]        preloader;
        logic               preloader_valid;

        opcode_multiply_unsigned  = (op == 3'b010);
        opcode_multiply_preload_a = (op == 3'b011);
        opcode_multiply_preload_b = (op == 3'b100);

        mul_out = 48'(signed'(a) * signed'(b));

        preloader = ((a[15] || opcode_multiply_preload_b) ? b          : 32'b0)
                  + ((b[31] || opcode_multiply_preload_a) ? {a, 16'b0} : 32'b0);

        preloader_valid = opcode_multiply_unsigned
                       || opcode_multiply_preload_a
                       || opcode_multiply_preload_b;

        if (acc_clr)
            return mul_out;
        else if (preloader_valid)
            return {preloader, 16'b0} + mul_out;
        else
            return ref_acc + mul_out;
    endfunction

    // Reciprocal LUT index: [7:4] = leading zeros (sat 15), [3:0] = mantissa
    function automatic logic [7:0] ref_recip_index(input logic [31:0] b);
        logic [7:0] idx;
        int lz, msb_pos, bit_pos;
        lz = 0;
        for (int i = 31; i >= 0; i--) begin
            if (b[i]) break;
            lz++;
        end
        if (lz > 15) lz = 15;

        idx[7:4] = lz[3:0];
        if (lz < 32) begin
            msb_pos = 31 - lz;
            for (int k = 0; k < 4; k++) begin
                bit_pos  = msb_pos - 1 - k;
                idx[3-k] = (bit_pos >= 0) ? b[bit_pos] : 1'b0;
            end
        end else begin
            idx[3:0] = 4'h0;
        end
        return idx;
    endfunction

    // -------------------------------------------------------------------------
    // Fuzzer
    // -------------------------------------------------------------------------
    int unsigned fuzz_ops_issued;
    int unsigned fuzz_checks_passed;
    int unsigned fuzz_checks_failed;
    int unsigned fuzz_recip_passed;
    int unsigned fuzz_recip_failed;

    localparam FUZZ_TRANSACTIONS      = 100_000_000;
    localparam FUZZ_VALID_PERCENT     = 90;
    localparam FUZZ_ACC_CLEAR_PERCENT = 10;

    logic fuzz_producer_done;

    task automatic fuzz_producer();
        scoreboard_entry_t entry;
        recip_entry_t      rentry;

        sb_head        = 0; sb_tail        = 0; sb_count        = 0;
        recip_sb_head  = 0; recip_sb_tail  = 0; recip_sb_count  = 0;
        fuzz_ops_issued = 0;
        ref_acc = '0;

        while(fuzz_ops_issued < FUZZ_TRANSACTIONS) begin
            @(posedge clk);
            input_valid       = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            input_a           = $urandom()[15:0];
            input_b           = $urandom()[31:0];
            accumulator_clear = ($urandom() % 100) < FUZZ_ACC_CLEAR_PERCENT;
            opcode            = 3'($urandom_range(1, 5));

            while(!input_valid) begin
                @(posedge clk);
                input_valid = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            end

            if (opcode == 3'b101) begin
                // Recip path — separate scoreboard, 1 fewer pipeline stage
                rentry.b        = input_b;
                rentry.expected = ref_recip_index(input_b);
                recip_sb_push(rentry);
            end else begin
                // DSP path (opcodes 001-100)
                ref_acc = ref_acc_update(input_a, input_b, accumulator_clear, opcode);
                entry.a            = input_a;
                entry.b            = input_b;
                entry.acc_snapshot = ref_acc;
                sb_push(entry);
            end

            fuzz_ops_issued++;
        end

        fuzz_producer_done = 1;
    endtask

    task automatic fuzz_consumer();
        scoreboard_entry_t entry;
        recip_entry_t      rentry;
        fuzz_checks_passed = 0;
        fuzz_checks_failed = 0;
        fuzz_recip_passed  = 0;
        fuzz_recip_failed  = 0;

        while(!fuzz_producer_done || sb_count > 0 || recip_sb_count > 0) begin
            @(posedge clk);

            if(result_valid) begin
                // Sample result and the format that produced it atomically.
                automatic logic [31:0] sampled_result = result;
                automatic logic [1:0]  sampled_fmt    = result_format;
                automatic logic [31:0] expected;
                sb_pop(entry);
                expected = apply_result_format(entry.acc_snapshot, sampled_fmt);
                if(sampled_result !== expected) begin
                    $error("[DSP FAIL] A=0x%04X B=0x%08X fmt=%02b got=0x%08X exp=0x%08X acc=0x%012X",
                           entry.a, entry.b, sampled_fmt, sampled_result, expected, entry.acc_snapshot);
                    fuzz_checks_failed++;
                end else begin
                    fuzz_checks_passed++;
                end
                // Change format AFTER reading — takes effect for future results
                result_format = 2'($urandom());
            end

            if(recip_valid) begin
                recip_sb_pop(rentry);
                if(recip_index !== rentry.expected) begin
                    $error("[RECIP FAIL] B=0x%08X got=0x%02X exp=0x%02X",
                           rentry.b, recip_index, rentry.expected);
                    fuzz_recip_failed++;
                end else begin
                    fuzz_recip_passed++;
                end
            end
        end

        $display("DSP   done. %0d passed, %0d failed.", fuzz_checks_passed, fuzz_checks_failed);
        $display("Recip done. %0d passed, %0d failed.", fuzz_recip_passed,  fuzz_recip_failed);
    endtask

    task automatic fuzz_test();
        $display("Starting, %0d transactions", FUZZ_TRANSACTIONS);

        fork
            fuzz_producer();
            fuzz_consumer();
        join

        if(fuzz_checks_failed > 0 || fuzz_recip_failed > 0)
            $error("[RESULT] FAILED — DSP: %0d mismatches, Recip: %0d mismatches",
                   fuzz_checks_failed, fuzz_recip_failed);
        else
            $display("[RESULT] PASSED — DSP: %0d verified, Recip: %0d verified",
                     fuzz_checks_passed, fuzz_recip_passed);
    endtask

    initial begin
        input_valid       = 0;
        opcode            = 3'b001;
        result_format     = 2'b01;
        accumulator_clear = 0;

        fuzz_test();

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

endmodule
