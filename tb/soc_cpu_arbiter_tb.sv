`timescale 1ns/1ps
`default_nettype none

module soc_cpu_arbiter_tb;
    // Set RNG Seed
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end

    // Construct the module being tested.
    logic         clk;
    logic         rst_n;

    logic       i_valid;
    logic       i_ready;
    logic       i_wren;
    logic[25:0] i_addr;

    logic       i_din_ready;
    logic[15:0] i_din;

    logic       i_dout_valid;
    logic[15:0] i_dout;


    logic       d_valid;
    logic       d_ready;
    logic       d_wren;
    logic[25:0] d_addr;

    logic       d_din_ready;
    logic[15:0] d_din;

    logic       d_dout_valid;
    logic[15:0] d_dout;


    logic       mem_valid;
    logic       mem_ready;
    logic       mem_wren;
    logic[25:0] mem_addr;

    logic       mem_din_ready;
    logic[15:0] mem_din;

    logic       mem_dout_valid;
    logic[15:0] mem_dout;
    soc_cpu_arbiter tb(
        .clk(clk),
        .rst_n(rst_n),

        .i_valid(i_valid),
        .i_ready(i_ready),
        .i_wren(i_wren),
        .i_addr(i_addr),

        .i_din_ready(i_din_ready),
        .i_din(i_din),

        .i_dout_valid(i_dout_valid),
        .i_dout(i_dout),


        .d_valid(d_valid),
        .d_ready(d_ready),
        .d_wren(d_wren),
        .d_addr(d_addr),

        .d_din_ready(d_din_ready),
        .d_din(d_din),

        .d_dout_valid(d_dout_valid),
        .d_dout(d_dout),


        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),

        .mem_din_ready(mem_din_ready),
        .mem_din(mem_din),

        .mem_dout_valid(mem_dout_valid),
        .mem_dout(mem_dout)
    );

    // Emulated RAM
    // 128 MB (The max size supported by the cache block)
    //

    localparam RAM_WORDS = 67_108_864;   // 2^26
    localparam BURST_WORDS = 16;
    localparam FUZZ_RAM_READY_PERCENT = 50; // Randomize the ready/valid signals

    logic[15:0] backing_ram   [0:RAM_WORDS-1];
    logic[15:0] reference_ram [0:RAM_WORDS-1];

    // Initialize contence with random data
    initial begin
        for(int i = 0; i < RAM_WORDS; i++) begin
            logic[15:0] rval;
            rval = $urandom()[15:0];
            backing_ram[i] = rval;
            reference_ram[i] = rval;
        end
    end

    typedef enum logic[1:0] {
        RAM_IDLE,
        RAM_READ,
        RAM_WRITE
    } ram_state_t;

    ram_state_t ram_state;
    logic[25:0] ram_burst_base;
    logic[3:0] ram_burst_cnt;

    // RAM access counters
    int unsigned ram_read_cycles;
    int unsigned ram_write_cycles;

    always_ff @ (posedge clk) begin
        mem_dout_valid <= 1'b0;
        mem_din_ready <= 1'b0;

        case(ram_state)
            RAM_IDLE: begin
                mem_ready <= ($urandom() % 100) < FUZZ_RAM_READY_PERCENT;
                if(mem_valid && mem_ready) begin
                        ram_burst_base <= mem_addr;
                        ram_burst_cnt <= '0;
                        mem_ready <= 1'b0;

                        if(mem_wren) begin
                            ram_state <= RAM_WRITE;
                            ram_write_cycles <= ram_write_cycles + 1;
                        end else begin
                            ram_state <= RAM_READ;
                            ram_read_cycles <= ram_read_cycles + 1;
                        end
                end
            end

            RAM_READ: begin
                if(($urandom() % 100) < FUZZ_RAM_READY_PERCENT) begin
                    mem_dout <= backing_ram[{ram_burst_base, ram_burst_cnt}[25:0]];
                    mem_dout_valid <= 1'b1;
                    ram_burst_cnt <= ram_burst_cnt + 1;

                    if(ram_burst_cnt == 4'(BURST_WORDS - 1)) begin
                        ram_state <= RAM_IDLE;
                        mem_ready <= 1'b1;
                    end
                end
            end

            RAM_WRITE: begin
                mem_din_ready <= ($urandom() % 100) < FUZZ_RAM_READY_PERCENT;

                if(mem_din_ready) begin
                    backing_ram[{ram_burst_base, ram_burst_cnt}[25:0]] <= mem_din;
                    ram_burst_cnt <= ram_burst_cnt + 1;

                    if(ram_burst_cnt == 4'(BURST_WORDS - 1)) begin
                        mem_din_ready <= 1'b0;
                        ram_state <= RAM_IDLE;
                        mem_ready <= 1'b1;
                    end
                end
            end

            default:
                ram_state <= RAM_IDLE;
        endcase

        if(!rst_n) begin
            ram_state <= RAM_IDLE;
            ram_burst_base <= '0;
            ram_burst_cnt <= '0;
            mem_ready <= 1'b1;
            mem_dout <= '0;
        end
    end

    // Fuzzer, Random Address Generat
    // Since max cachable ram is big, 128 MB
    // This is taken from the cpu cache fuzzer

    localparam SAME_CACHE_LINE = 80;
    localparam SAME_INDEX = 10; // Different TAG
    // Rest is fully random

    // Set 8 random base addresses, cache alined
    logic[31:0] hot_anchors[0:7];

    initial begin
        for(int i = 0; i < 8; i++) begin
            hot_anchors[i] = { 5'h0, $urandom()[26:5], 5'b0};
        end
    end

    function automatic logic[31:0] gen_address();
        logic[31:5] anchor;
        logic[6:0] mode;
        logic[3:0] offset;
        logic[11:0] new_tag;


        mode = $urandom()[6:0] % 100;
        anchor = hot_anchors[$urandom() % 8][31:5];

        if(mode < SAME_CACHE_LINE) begin
            // Same cache line
            offset = $urandom()[3:0];
            gen_address = {anchor[31:5], offset, 1'b0};
        end else if(mode < SAME_INDEX) begin
            // Same index, different tag, guaranteed thrash
            new_tag    = $urandom()[11:0];
            gen_address = {5'b0, new_tag[11:0], anchor[14:5], 5'b0};
        end else begin
            // Fully random, aligned to 16-bit word
            gen_address = {5'b0, $urandom()[26:1], 1'b0};
        end
    endfunction

    // Scoreboards (one instance per master)
    //
    //
    //
    
    localparam int SB_DEPTH = 16;

    typedef struct {
        logic[25:0] base;
        logic[15:0] expected[0:BURST_WORDS - 1];
    } sb_entry_t;

    // ICACHE
    //
    sb_entry_t i_sb[0:SB_DEPTH-1];
    int unsigned i_sb_head;
    int unsigned i_sb_tail;
    int unsigned i_sb_count;

    task automatic i_sb_push(input sb_entry_t e);
        if (i_sb_count == SB_DEPTH) begin
            $error("[SB-I] scoreboard overflow, increase SB_DEPTH");
            $finish;
        end
        i_sb[i_sb_tail] = e;
        i_sb_tail  = (i_sb_tail + 1) % SB_DEPTH;
        i_sb_count++;
    endtask
 
    task automatic i_sb_pop(output sb_entry_t e);
        if (i_sb_count == 0) begin
            $error("[SB-I] scoreboard underflow, spurious i_dout_valid");
            $finish;
        end
        e          = i_sb[i_sb_head];
        i_sb_head  = (i_sb_head + 1) % SB_DEPTH;
        i_sb_count--;
    endtask

    // DCACHE
    sb_entry_t d_sb[0:SB_DEPTH-1];
    int unsigned d_sb_head;
    int unsigned d_sb_tail;
    int unsigned d_sb_count;

        task automatic d_sb_push(input sb_entry_t e);
        if (d_sb_count == SB_DEPTH) begin
            $error("[SB-D] scoreboard overflow – increase SB_DEPTH");
            $finish;
        end
        d_sb[d_sb_tail] = e;
        d_sb_tail  = (d_sb_tail + 1) % SB_DEPTH;
        d_sb_count++;
    endtask
 
    task automatic d_sb_pop(output sb_entry_t e);
        if (d_sb_count == 0) begin
            $error("[SB-D] scoreboard underflow – spurious d_dout_valid");
            $finish;
        end
        e          = d_sb[d_sb_head];
        d_sb_head  = (d_sb_head + 1) % SB_DEPTH;
        d_sb_count--;
    endtask

    // Stat Counters
    //
    int unsigned i_reads_issued,  i_writes_issued;
    int unsigned d_reads_issued,  d_writes_issued;
    int unsigned i_checks_passed, i_checks_failed;
    int unsigned d_checks_passed, d_checks_failed;
 
    logic i_producer_done;
    logic d_producer_done;

    // Parameters
    localparam int FUZZ_BURSTS      = 50_000;  // burst transactions per master
    localparam int VALID_PCT_I      = 85;      // % cycles i_valid asserted
    localparam int VALID_PCT_D      = 85;
    //localparam int WRITE_PCT        = 50;      // % of bursts that are writes

    // Generate ICACHE Commands
    task automatic i_producer();
        logic[25:0] base;
        logic[15:0] wdata[0:BURST_WORDS-1];
        logic       is_write;
        sb_entry_t  entry;
        int         word_idx;

        // Setup queue and stats
        i_sb_head = 0; i_sb_tail = 0; i_sb_count = 0;
        i_reads_issued = 0;
        i_writes_issued = 0;

        // Do the transactions
        for(int burst = 0; burst < FUZZ_BURSTS; burst++) begin
            base = gen_address()[30:5];
            is_write = 0;

            // Send the  Command
            @(negedge clk);
            i_valid = ($urandom() % 100) < VALID_PCT_I;
            i_wren = is_write;
            i_addr = base;
            @(posedge clk);

            // Wait for the command to be accepted
            while(!(i_valid && i_ready)) begin
                @(negedge clk);
                i_valid = ($urandom() % 100) < VALID_PCT_I;
                @(posedge clk);
            end

            // Handshake, deassert
            @(posedge clk);
            i_valid = 1'b0;

            if(is_write) begin
                // Write burst, wait for din
                for(int w = 0; w < BURST_WORDS; w++)
                    wdata[w] = $random()[15:0];

                    // Update reference
                    for(int w = 0; w < BURST_WORDS; w++)
                        reference_ram[{base, 4'(w)}[25:0]] = wdata[w];
                    
                    // Burst counting
                    word_idx = 0;
                    while(word_idx < BURST_WORDS) begin
                        @(posedge clk);
                        if(i_din_ready) begin
                            i_din = wdata[word_idx];
                            word_idx++;
                        end
                    end

                    @(posedge clk);
                    i_writes_issued++;
            end else begin
                // Read burst, similar deal
                entry.base = base;
                for(int w = 0; w < BURST_WORDS; w++)
                    entry.expected[w] = reference_ram[{base, 4'(w)}[25:0]];
                i_sb_push(entry);
                i_reads_issued++;
            end
        end

        $display("[I-PROD] done. reads=%0d writes=%0d", i_reads_issued, i_writes_issued);
        i_producer_done = 1;
    endtask

    // Exact copy of i producer
    task automatic d_producer();
        logic[25:0] base;
        logic[15:0] wdata[0:BURST_WORDS-1];
        logic       is_write;
        sb_entry_t  entry;
        int         word_idx;

        // Setup queue and stats
        d_sb_head = 0; d_sb_tail = 0; d_sb_count = 0;
        d_reads_issued = 0;
        d_writes_issued = 0;

        // Do the transactions
        for(int burst = 0; burst < FUZZ_BURSTS; burst++) begin
            base = gen_address()[30:5];
            is_write = 0;

            // Send the  Command
            @(negedge clk);
            d_valid = ($urandom() % 100) < VALID_PCT_D;
            d_wren = is_write;
            d_addr = base;
            @(posedge clk);

            // Wait for the command to be accepted
            while(!(d_valid && d_ready)) begin
                @(negedge clk);
                d_valid = ($urandom() % 100) < VALID_PCT_D;
                @(posedge clk);
            end

            // Handshake, deassert
            @(posedge clk);
            d_valid = 1'b0;

            if(is_write) begin
                // Write burst, wait for din
                for(int w = 0; w < BURST_WORDS; w++)
                    wdata[w] = $random()[15:0];

                    // Update reference
                    for(int w = 0; w < BURST_WORDS; w++)
                        reference_ram[{base, 4'(w)}[25:0]] = wdata[w];
                    
                    // Burst counting
                    word_idx = 0;
                    while(word_idx < BURST_WORDS) begin
                        @(posedge clk);
                        if(d_din_ready) begin
                            d_din = wdata[word_idx];
                            word_idx++;
                        end
                    end

                    @(posedge clk);
                    d_writes_issued++;
            end else begin
                // Read burst, similar deal
                entry.base = base;
                for(int w = 0; w < BURST_WORDS; w++)
                    entry.expected[w] = reference_ram[{base, 4'(w)}[25:0]];
                d_sb_push(entry);
                d_reads_issued++;
            end
        end

        $display("[D-PROD] done. reads=%0d writes=%0d", d_reads_issued, d_writes_issued);
        d_producer_done = 1;
    endtask

    // ICACHE Consumer
    //
    
    task automatic i_consumer();
        sb_entry_t  entry;
        logic[15:0] recv[0:BURST_WORDS-1];
        int         word_idx;
        logic       burst_ok;

        i_checks_passed = 0;
        i_checks_failed = 0;

        // Collect a full burst first
        while (!i_producer_done || i_sb_count > 0) begin
            word_idx = 0;
            while(word_idx < BURST_WORDS) begin
                @(posedge clk);
                if (i_dout_valid) begin
                    recv[word_idx] = i_dout;
                    word_idx++;
                end
                // Bail out early if producer finished and board drained
                if (i_producer_done && i_sb_count == 0 && word_idx == 0)
                    break;

            end

            // Then aquire it
            if (word_idx == 0) break; // nothing left to check

            // Pop matching scoreboard entry and compare
            i_sb_pop(entry);
            burst_ok = 1'b1;
            for (int w = 0; w < BURST_WORDS; w++) begin
                if (recv[w] !== entry.expected[w]) begin
                    $error("[FAIL-I] base=0x%07X word[%0d] got=0x%04X expected=0x%04X",
                           entry.base, w, recv[w], entry.expected[w]);
                    burst_ok = 1'b0;
                end
            end

            if (burst_ok) i_checks_passed++;
            else          i_checks_failed++;
        end

        $display("[I-CONS] done. passed=%0d failed=%0d", i_checks_passed, i_checks_failed);
    endtask

    // Exact copy of the icache consumer
    task automatic d_consumer();
        sb_entry_t  entry;
        logic[15:0] recv[0:BURST_WORDS-1];
        int         word_idx;
        logic       burst_ok;

        d_checks_passed = 0;
        d_checks_failed = 0;

        // Collect a full burst first
        while (!d_producer_done || d_sb_count > 0) begin
            word_idx = 0;
            while(word_idx < BURST_WORDS) begin
                @(posedge clk);
                if (d_dout_valid) begin
                    recv[word_idx] = d_dout;
                    word_idx++;
                end
                // Bail out early if producer finished and board drained
                if (d_producer_done && d_sb_count == 0 && word_idx == 0)
                    break;

            end

            // Then aquire it
            if (word_idx == 0) break; // nothing left to check

            // Pop matching scoreboard entry and compare
            d_sb_pop(entry);
            burst_ok = 1'b1;
            for (int w = 0; w < BURST_WORDS; w++) begin
                if (recv[w] !== entry.expected[w]) begin
                    $error("[FAIL-D] base=0x%07X word[%0d] got=0x%04X expected=0x%04X",
                           entry.base, w, recv[w], entry.expected[w]);
                    burst_ok = 1'b0;
                end
            end

            if (burst_ok) d_checks_passed++;
            else          d_checks_failed++;
        end

        $display("[D-CONS] done. passed=%0d failed=%0d", d_checks_passed, d_checks_failed);
    endtask

    // Fuzzer, Scoreboard System
    // Used to rapid fire request
    //

    task automatic fuzz_test();
        i_producer_done = 1'b0;
        d_producer_done = 1'b0;

        fork
            i_producer();
            d_producer();
            i_consumer();
            d_consumer();
        join

        $display("  I-cache : reads=%0d writes=%0d | pass=%0d fail=%0d",
                 i_reads_issued, i_writes_issued, i_checks_passed, i_checks_failed);
        $display("  D-cache : reads=%0d writes=%0d | pass=%0d fail=%0d",
                 d_reads_issued, d_writes_issued, d_checks_passed, d_checks_failed);
 
        if (i_checks_failed > 0 || d_checks_failed > 0) begin
            $display("[RESULT] FAILED - %0d I-mismatches, %0d D-mismatches",
                     i_checks_failed, d_checks_failed);
        end else begin
            $display("[RESULT] PASSED - all %0d burst reads verified",
                     i_checks_passed + d_checks_passed);
        end

    endtask


    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, soc_cpu_arbiter_tb);

        // Initialise CPU-side inputs
        i_valid         = 1'b0;
        d_valid         = 1'b0;

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        fuzz_test();

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end


endmodule
