`timescale 1ns/1ps
`default_nettype none

module mem_hyper_tb;

    // -------------------------------------------------------------------------
    // Clock / reset
    // -------------------------------------------------------------------------
    localparam int CLK_PERIOD = 10; // 100 MHz

    // No inline initialiser on clk — avoids PROCASSINIT with always
    logic clk;
    logic rst_n;

    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // -------------------------------------------------------------------------
    // DUT ports
    // -------------------------------------------------------------------------
    // data_latency is a constant for this TB; declare as localparam and wire it
    // so Verilator never sees it written both in an initial block and an always.
    localparam logic [6:0] DATA_LATENCY = 7'd16; // 6 CA cycles before data

    /* verilator lint_off UNUSEDSIGNAL */
    logic        hyperram_ck;
    logic        hyperram_ck_n;
    logic        hyperram_rwds_out;
    logic        hyperram_rwds_oe;
    logic        hyperram_d_oe;
    logic        hyperram_rst_n;
    /* verilator lint_on UNUSEDSIGNAL */

    logic [7:0]  hyperram_do;
    logic [7:0]  hyperram_di;
    logic        hyperram_cs_n;

    logic        cmd_valid;
    logic        cmd_ready;
    logic        cmd_wren;
    logic        cmd_as;
    logic [25:0] cmd_address;

    logic [15:0] din;
    logic        din_ready;

    logic [15:0] dout;
    logic        dout_valid;

    // -------------------------------------------------------------------------
    // DUT
    // -------------------------------------------------------------------------
    mem_hyper dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .data_latency     (DATA_LATENCY),
        .hyperram_cs_n    (hyperram_cs_n),
        .hyperram_ck      (hyperram_ck),
        .hyperram_ck_n    (hyperram_ck_n),
        .hyperram_rwds_out(hyperram_rwds_out),
        .hyperram_rwds_oe (hyperram_rwds_oe),
        .hyperram_do      (hyperram_do),
        .hyperram_di      (hyperram_di),
        .hyperram_d_oe    (hyperram_d_oe),
        .hyperram_rst_n   (hyperram_rst_n),
        .cmd_valid        (cmd_valid),
        .cmd_ready        (cmd_ready),
        .cmd_wren         (cmd_wren),
        .cmd_as           (cmd_as),
        .cmd_address      (cmd_address),
        .din              (din),
        .din_ready        (din_ready),
        .dout             (dout),
        .dout_valid       (dout_valid)
    );

    // -------------------------------------------------------------------------
    // Simple HyperRAM model — 16 x 16-bit words (32 bytes)
    // Purely synchronous on posedge clk; reset via rst_n synchronously to
    // avoid SYNCASYNCNET.
    // -------------------------------------------------------------------------
    logic [15:0] ram        [0:15];
    logic [15:0] write_data [0:15];

    logic [3:0] model_word_idx;
    logic       model_byte_sel;
    logic       model_active;
    logic [6:0] model_counter;
    logic       model_in_data;
    logic       model_wren;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            model_counter  <= 7'd0;
            model_in_data  <= 1'b0;
            model_word_idx <= 4'd0;
            model_byte_sel <= 1'b0;
            model_active   <= 1'b0;
            model_wren     <= 1'b0;
            hyperram_di    <= 8'h00;
        end else begin
            // CS de-asserted — idle
            if (hyperram_cs_n) begin
                model_active   <= 1'b0;
                model_in_data  <= 1'b0;
                hyperram_di    <= 8'h00;
            end

            // CS just asserted — start a new transaction
            if (!hyperram_cs_n && !model_active) begin
                model_active   <= 1'b1;
                model_counter  <= 7'd0;
                model_in_data  <= 1'b0;
                model_word_idx <= 4'd0;
                model_byte_sel <= 1'b0;
                // bit 7 of first CA byte: 1=read, 0=write  →  wren = ~bit7
                model_wren     <= ~hyperram_do[7];
            end

            if (model_active) begin
                // CA / latency phase
                if (!model_in_data) begin
                    if (model_counter == DATA_LATENCY)
                        model_in_data <= 1'b1;
                    else
                        model_counter <= model_counter + 7'd1;
                end

                // Data phase
                if (model_in_data) begin
                    if (model_wren) begin
                        // Capture write bytes
                        if (!model_byte_sel)
                            write_data[model_word_idx][7:0]  <= hyperram_do;
                        else begin
                            write_data[model_word_idx][15:8] <= hyperram_do;
                            ram[model_word_idx] <= {hyperram_do,
                                                    write_data[model_word_idx][7:0]};
                            model_word_idx <= model_word_idx + 4'd1;
                        end
                    end else begin
                        // Drive read data one cycle ahead so it's stable
                        hyperram_di <= model_byte_sel
                                       ? ram[model_word_idx][15:8]
                                       : ram[model_word_idx][7:0];
                        if (model_byte_sel)
                            model_word_idx <= model_word_idx + 4'd1;
                    end
                    model_byte_sel <= ~model_byte_sel;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // Write payload — 16 words
    // -------------------------------------------------------------------------
    localparam logic [15:0] WRITE_WORDS [0:15] = '{
        16'h0011, 16'h0022, 16'h0033, 16'h0044,
        16'h0055, 16'h0066, 16'h0077, 16'h0088,
        16'h0099, 16'h00AA, 16'h00BB, 16'h00CC,
        16'h00DD, 16'h00EE, 16'h00FF, 16'h1234
    };

    int errors;

    // -------------------------------------------------------------------------
    // Stimulus + checking
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, mem_hyper_tb);

        // Initialise driven signals
        rst_n       = 1'b0;
        cmd_valid   = 1'b0;
        cmd_wren    = 1'b0;
        cmd_as      = 1'b0;
        cmd_address = 26'd0;
        din         = 16'd0;
        errors      = 0;

        // ------------------------------------------------------------------
        // Reset — hold for 4 cycles
        // ------------------------------------------------------------------
        repeat(4) @(posedge clk);
        #1;
        rst_n = 1'b1;
        repeat(2) @(posedge clk);
        #1;

        // ==================================================================
        // WRITE BURST
        // First din word must be valid at the same time as cmd_valid.
        // ==================================================================
        $display("\n=== WRITE BURST ===");
        cmd_wren    = 1'b1;
        cmd_as      = 1'b0;
        cmd_address = 26'h0000001;
        din         = WRITE_WORDS[0];
        cmd_valid   = 1'b1;

        @(posedge clk iff cmd_ready);
        #1;
        cmd_valid = 1'b0;

        // Feed words 1-15 as din_ready pulses arrive
        for (int i = 1; i < 16; i++) begin
            @(posedge clk iff din_ready);
            #1;
            din = WRITE_WORDS[i];
        end

        // Wait for transfer to complete (CS deasserts)
        @(posedge clk iff hyperram_cs_n);
        repeat(2) @(posedge clk);
        #1;

        // Check all 16 words landed in the RAM model
        $display("Write verification:");
        for (int i = 0; i < 16; i++) begin
            if (ram[i] !== WRITE_WORDS[i]) begin
                $display("  FAIL word[%0d]: expected 0x%04h, got 0x%04h",
                         i, WRITE_WORDS[i], ram[i]);
                errors++;
            end else begin
                $display("  OK   word[%0d] = 0x%04h", i, ram[i]);
            end
        end

        // ==================================================================
        // READ BURST
        // ==================================================================
        $display("\n=== READ BURST ===");
        cmd_wren    = 1'b0;
        cmd_as      = 1'b0;
        cmd_address = 26'h0000001;
        cmd_valid   = 1'b1;

        @(posedge clk iff cmd_ready);
        #1;
        cmd_valid = 1'b0;

        // Collect and verify 16 dout words
        $display("Read verification:");
        for (int i = 0; i < 16; i++) begin
            @(posedge clk iff dout_valid);
            #1;
            if (dout !== WRITE_WORDS[i]) begin
                $display("  FAIL dout[%0d]: expected 0x%04h, got 0x%04h",
                         i, WRITE_WORDS[i], dout);
                errors++;
            end else begin
                $display("  OK   dout[%0d] = 0x%04h", i, dout);
            end
        end

        @(posedge clk iff hyperram_cs_n);
        repeat(2) @(posedge clk);

        // ==================================================================
        // Summary
        // ==================================================================
        $display("\n=== RESULT: %0d error(s) ===", errors);
        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TESTS FAILED");

        $finish;
    end

    // -------------------------------------------------------------------------
    // Watchdog
    // -------------------------------------------------------------------------
    initial begin
        #500000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
