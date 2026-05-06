`timescale 1ns/1ps
`default_nettype none

// This test the CPU 32 bit to 16 bit bus converter.
// Pretty simple

module width_conv_32_16_tb;
    // Set RNG Seed
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end

    // Construct the module being tested.
    logic         clk;
    logic         rst_n;

    logic       s_valid;
    logic       s_ready;
    logic[31:0] s_addr;
    logic       s_wren;
    logic[31:0] s_write_data;
    logic[3:0]  s_write_mask;

    logic       s_rsp_valid;
    logic[31:0] s_rsp_data;


    logic       d_valid;
    logic       d_ready;
    logic[31:0] d_addr;
    logic       d_wren;
    logic[15:0] d_write_data;
    logic[1:0]  d_write_mask;

    logic       d_rsp_valid;
    logic[15:0] d_rsp_data;

    width_conv_32_16 tb(
        .clk(clk),
        .rst_n(rst_n),

        .s_valid(s_valid),
        .s_ready(s_ready),
        .s_addr(s_addr),
        .s_wren(s_wren),
        .s_write_data(s_write_data),
        .s_write_mask(s_write_mask),
        
        .s_rsp_valid(s_rsp_valid),
        .s_rsp_data(s_rsp_data),
        

        .d_valid(d_valid),
        .d_ready(d_ready),
        .d_addr(d_addr),
        .d_wren(d_wren),
        .d_write_data(d_write_data),
        .d_write_mask(d_write_mask),

        .d_rsp_valid(d_rsp_valid),
        .d_rsp_data(d_rsp_data)
    );

    // Emulated 16 bit RAM
    // 128 MB
    //
    localparam RAM_WORDS = 67_108_864;   // 2^26
    localparam FUZZ_RAM_READY_PERCENT = 50; 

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

    always_ff @ (posedge clk) begin
        d_ready <= ($urandom() % 100) < FUZZ_RAM_READY_PERCENT;

        d_rsp_valid <= 0;
        if(d_valid && d_ready) begin
            if(d_wren) begin
                if(d_write_mask[0]) backing_ram[d_addr[26:1]][7:0] <= d_write_data[7:0];
                if(d_write_mask[1]) backing_ram[d_addr[26:1]][15:8] <= d_write_data[15:8];
            end else begin
                d_rsp_data <= backing_ram[d_addr[26:1]];
                d_rsp_valid <= 1;
            end
        end
    end

    // Fuzzer, Random Address Generat
    // Since max cachable ram is big, 128 MB
    // The vast majority of random addresses would just be clashes
    // We want to test more local addresses for realistic behavior
    // So I made a function for that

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

    // Fuzzer, Scoreboard System
    // Used to rapid fire request
    // I copyed this from the cache system
    //

    typedef struct {
        logic[31:0] address;
        logic[31:0] expected;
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

    // Fuzzer Main
    // Load the cache with random request
    //

    // Scoreboard
    int unsigned fuzz_reads_issued;
    int unsigned fuzz_writes_issued;
    int unsigned fuzz_checks_passed;
    int unsigned fuzz_checks_failed;

    localparam FUZZ_TRANSACTIONS = 1_000;
    localparam FUZZ_VALID_PERCENT = 90; // Randomize the cmd valid signal

    logic fuzz_producer_done;

    task automatic fuzz_producer();
        logic[31:0]        addr;
        logic[31:0]        wdata;
        logic[3:0]         wmask;
        logic              is_write;
        scoreboard_entry_t entry;

        sb_head  = 0;
        sb_tail  = 0;
        sb_count = 0;
        fuzz_reads_issued  = 0;
        fuzz_writes_issued = 0;

        for(int i = 0; i < FUZZ_TRANSACTIONS; i++) begin
            addr     = gen_address();
            is_write = ($urandom() % 3 == 0); // ~33% writes
            wdata    = $urandom()[31:0];
            wmask =    $urandom()[3:0];

            @(posedge clk);
            s_valid      = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            s_addr    = addr;
            s_wren       = is_write;
            s_write_data = wdata;
            s_write_mask = wmask;

            while(!(s_ready & s_valid)) begin
                @(posedge clk);
                s_valid = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            end

            // Update reference model at issue time
            if(is_write) begin
                if(wmask[3]) reference_ram[{addr[26:2], 1'b1}][15:8] = wdata[31:24];
                if(wmask[2]) reference_ram[{addr[26:2], 1'b1}][7:0]  = wdata[23:16];
                if(wmask[1]) reference_ram[{addr[26:2], 1'b0}][15:8]  = wdata[15:8];
                if(wmask[0]) reference_ram[{addr[26:2], 1'b0}][7:0]  = wdata[7:0];
                fuzz_writes_issued++;
            end else begin
                // Push expected result to scoreboard
                entry.address  = addr;
                entry.expected = {reference_ram[{addr[26:2], 1'b1}], reference_ram[{addr[26:2], 1'b0}]};
                sb_push(entry);
                fuzz_reads_issued++;
            end
        end

        $display("Producer done. %0d reads, %0d writes issued.",
                 fuzz_reads_issued, fuzz_writes_issued);

        fuzz_producer_done = 1;
    endtask

    task automatic fuzz_consumer();
        scoreboard_entry_t entry;
        fuzz_checks_passed = 0;
        fuzz_checks_failed = 0;

        // Keep consuming until all reads are checked
        while(!fuzz_producer_done || sb_count > 0) begin

            @(posedge clk);

            if(s_rsp_valid) begin
                sb_pop(entry);

                if(s_rsp_data !== entry.expected) begin
                    $error("[FAIL] addr=0x%08X got=0x%04X expected=0x%04X",
                           entry.address, s_rsp_data, entry.expected);
                    fuzz_checks_failed++;
                end else begin
                    fuzz_checks_passed++;
                end
            end
        end

        $display("Consumer done. %0d passed, %0d failed.",
                 fuzz_checks_passed, fuzz_checks_failed);
    endtask

    task automatic fuzz_test();
        $display("Starting, %0d transactions", FUZZ_TRANSACTIONS);

        fork
            fuzz_producer();
            fuzz_consumer();
        join

        if(fuzz_checks_failed > 0)
            $error("FAILED, %0d mismatches", fuzz_checks_failed);
        else
            $display("PASSED, all %0d reads verified", fuzz_checks_passed);
    endtask

    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, width_conv_32_16);

        // Initialise CPU-side inputs
        s_valid         = 1'b0;
        s_wren          = 1'b0;
        s_addr          = '0;
        s_write_data    = '0;
        s_write_mask    = '0;

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // Now fuzz it
        fuzz_test();

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{d_addr[31:27], d_addr[0], s_addr[1:0]};
endmodule
