`timescale 1ns/1ps

// This test soc_cpu_cache.sv
// It starts with a simple smoke test to make sure it works as expected
// Then the fuzz test randomizes memory timing and request
// And verifys their outputs.

module soc_cpu_cache_tb;
    // Set RNG Seed
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end

    // Construct the Cache
    logic clk;
    logic rst_n;

    logic       cmd_valid;
    logic       cmd_ready;
    logic       cmd_wren;
    logic[31:0] cmd_address;
    logic[15:0] cmd_write_data;
    logic[1:0]  cmd_write_mask;

    logic       rsp_valid;
    logic[15:0] rsp_data;

    logic       mem_valid;
    logic       mem_ready;
    logic       mem_wren;
    logic[25:0] mem_addr;

    logic[15:0] mem_din;
    logic       mem_din_ready;

    logic[15:0] mem_dout;
    logic       mem_dout_valid;

    logic       mnt_valid;
    logic       mnt_ready;
    logic       mnt_flush;
    logic[9:0]  mnt_index;


    logic fence;

    soc_cpu_cache tb(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),
        .cmd_wren(cmd_wren),
        .cmd_address(cmd_address),
        .cmd_write_data(cmd_write_data),
        .cmd_write_mask(cmd_write_mask),

        .rsp_valid(rsp_valid),
        .rsp_data(rsp_data),

        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),

        .mem_din(mem_din),
        .mem_din_ready(mem_din_ready),
        
        .mem_dout(mem_dout),
        .mem_dout_valid(mem_dout_valid),

        .mnt_valid(mnt_valid),
        .mnt_ready(mnt_ready),
        .mnt_flush(mnt_flush),
        .mnt_index(mnt_index),

        .fence(fence)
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

    // Transfer Task
    // Uses as an abstraction for the testbench
    //

    task automatic cache_read(
        input logic[31:0] address,
        output logic[15:0] data
    );
        @(posedge(clk));
        cmd_valid = 1'b1;
        cmd_wren = 1'b0;
        cmd_address = address;
        cmd_write_data = '0;
        cmd_write_mask = 2'h3;

        // Wait for cmd_ready handshake
        while (!cmd_ready) @(posedge clk);

        // Deassert after handshake
        @(posedge clk);
        cmd_valid = 1'b0;

        // Wait for response
        while(!rsp_valid) @(posedge clk);
        data = rsp_data;
    endtask

    task automatic cache_write(
        input logic[31:0] address,
        input logic[15:0] data,
        input logic[1:0]  mask
    );
        @(posedge clk);
        cmd_valid = 1'b1;
        cmd_wren = 1'b1;
        cmd_address = address;
        cmd_write_data = data;
        cmd_write_mask = mask;

        // Wait for handshake
        while(!cmd_ready) @(posedge clk);

        // Deassert on following cycle
        @(posedge clk);
        cmd_valid = 1'b0;

        // All  Good
    endtask

    task automatic cache_flush(
        input logic[9:0] tag
    );
        @(posedge clk);
        mnt_valid = 1'b1;
        mnt_flush = 1'b1;
        mnt_index = tag;

        // Wait for handshake
        while(!mnt_ready) @(posedge clk);

        // Deassert on following cycle
        @(posedge clk);
        mnt_valid = 1'b0;

        // All  Good
    endtask

    task automatic cache_invalidate(
        input logic[9:0] tag
    );
        @(posedge clk);
        mnt_valid = 1'b1;
        mnt_flush = 1'b0;
        mnt_index = tag;

        // Wait for handshake
        while(!mnt_ready) @(posedge clk);

        // Deassert on following cycle
        @(posedge clk);
        mnt_valid = 1'b0;

        // All  Good
    endtask

    // Smoke Test
    // Insures the Cache remotely works
    //
    task automatic smoke_test(
        input logic[31:0] write_address,
        input logic[15:0] write_data,
        input logic[1:0]  write_mask,

        input logic[31:0] read_address
    );
        logic[15:0] expected;
        logic[15:0] read_value;

        // Write out value
        cache_write(write_address, write_data, write_mask);

        // Update reference RAM respecting write mask
        if (write_mask[0]) reference_ram[write_address[26:1]][7:0]  = write_data[7:0];
        if (write_mask[1]) reference_ram[write_address[26:1]][15:8] = write_data[15:8];

        cache_read(read_address, read_value);

        expected = reference_ram[read_address[26:1]];

        if (read_value != expected) begin
            $error("[FAIL] got 0x%08X  expected 0x%08X", read_value, expected);
        end
    endtask

    task automatic assert_ram_cycles(
        input int unsigned expected_reads,
        input int unsigned expected_writes
    );
        if (ram_read_cycles != expected_reads)
            $error("[FAIL] RAM read cycles: got %0d, expected %0d", ram_read_cycles, expected_reads);
        if (ram_write_cycles != expected_writes)
            $error("[FAIL] RAM write cycles: got %0d, expected %0d", ram_write_cycles, expected_writes);
    endtask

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
    // Used to rapid fire request.
    typedef struct {
        logic[31:0] address;
        logic[15:0] expected;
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

    localparam FUZZ_TRANSACTIONS = 10_000_000;
    localparam FUZZ_VALID_PERCENT = 90; // Randomize the cmd valid signal

    logic fuzz_producer_done;

    task automatic fuzz_producer();
        logic[31:0]        addr;
        logic[15:0]        wdata;
        logic[1:0]         wmask;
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
            wdata    = $urandom()[15:0];

            // Random byte mask, full word, high byte, low byte, or both
            case($urandom() % 4)
                0: wmask = 2'b11;
                1: wmask = 2'b10;
                2: wmask = 2'b01;
                3: wmask = 2'b11;
            endcase

            @(posedge clk);
            cmd_valid      = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            cmd_address    = addr;
            cmd_wren       = is_write;
            cmd_write_data = wdata;
            cmd_write_mask = wmask;

            while(!(cmd_ready & cmd_valid)) begin
                @(posedge clk);
                cmd_valid = (($urandom() % 100) < FUZZ_VALID_PERCENT);
            end

            // Update reference model at issue time
            if(is_write) begin
                if(wmask[1]) reference_ram[addr[26:1]][15:8] = wdata[15:8];
                if(wmask[0]) reference_ram[addr[26:1]][7:0]  = wdata[7:0];
                fuzz_writes_issued++;
            end else begin
                // Push expected result to scoreboard
                entry.address  = addr;
                entry.expected = reference_ram[addr[26:1]];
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

            if(rsp_valid) begin
                sb_pop(entry);

                if(rsp_data !== entry.expected) begin
                    $error("[FAIL] addr=0x%08X got=0x%04X expected=0x%04X",
                           entry.address, rsp_data, entry.expected);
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
            $error("[FAILED] FAILED, %0d mismatches", fuzz_checks_failed);
        else
            $display("[FAILED] PASSED, all %0d reads verified", fuzz_checks_passed);
    endtask

    initial begin
        // Dump
        //$dumpfile("simulation.vcd");
        //$dumpvars(0, soc_cpu_cache_tb);

        // Initialise CPU-side inputs
        cmd_valid   = 1'b0;
        cmd_wren    = 1'b0;
        cmd_address = '0;
        cmd_write_data    = '0;

        mnt_valid = 0;
        mnt_flush = 0;
        mnt_index = 0;




        cmd_write_mask    = 2'h3;

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        $display("Begin Smoke Test");

        // Write to 0 with DE, filling cache line 0
        // Read 0x24, filling cache line 1
        smoke_test(0, 'hDE, 2'b11, 'h24);
        assert_ram_cycles(2, 0);

        // Now force cache line 1 to flush by writing to a thrashing line
        // Then read back the first value we ever wrote
        smoke_test('h8000, 'hAA, 2'b11, 'h0);
        assert_ram_cycles(4, 2);

        // All of these should be cached
        smoke_test('h20, 'h00, 2'b11, 'h2E);
        smoke_test('h22, 'h00, 2'b11, 'h2C);
        smoke_test('h24, 'h00, 2'b11, 'h2A);
        smoke_test('h26, 'h00, 2'b11, 'h28);
        smoke_test('h28, 'h00, 2'b11, 'h26);
        smoke_test('h2A, 'h00, 2'b11, 'h24);
        smoke_test('h2C, 'h00, 2'b11, 'h22);
        smoke_test('h2E, 'h00, 2'b11, 'h20);

        // Write only high byte, verify low byte unchanged
        smoke_test('h30, 16'hFF00, 2'b10, 'h20);
        smoke_test('h30, 16'h00FF, 2'b01, 'h20);

        assert_ram_cycles(4, 2);

        // Read cache line 1 again, should be cached
        smoke_test(0, 'hDE, 2'b11, 'h24);
        assert_ram_cycles(4, 2);

        // Now flush it, read it again, it should trigger a write
        cache_flush(1);
        repeat(32) @(posedge clk);
        assert_ram_cycles(4, 3);
        smoke_test(0, 'hDE, 2'b11, 'h24);
        assert_ram_cycles(4, 3);

        // Since we flushed it first, we can now invalidate it, trigger another read,
        // Without curropting memory
        cache_invalidate(1);
        repeat(32) @(posedge clk);
        assert_ram_cycles(4, 3); // Should be no action yet
        smoke_test(0, 'hDE, 2'b11, 'h24); // Action
        assert_ram_cycles(5, 3);


        // let rsp valid go 0
        @(posedge clk);
        while(rsp_valid) @(posedge clk);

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
    assign _unused_ok = &{fence};

endmodule
