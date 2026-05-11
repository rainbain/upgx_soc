// This module is the top level simulation for the System CPU
// Its not a fuzzer, just a smoke test.

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_top_tb;
    logic       clk;
    logic       rst_n;

    logic       mem_valid;
    logic       mem_ready;
    logic       mem_wren;
    logic[25:0] mem_addr;

    logic       mem_din_ready;
    logic[15:0] mem_din;

    logic       mem_dout_valid;
    logic[15:0] mem_dout;

    logic       perf_valid;
    logic       perf_ready;
    logic[15:0] perf_address;
    logic       perf_wren;
    logic[15:0] perf_write_data;

    logic       perf_rsp_valid;
    logic[15:0] perf_rsp_data;

    logic       mmio_valid;
    logic       mmio_ready;
    logic[7:0]  mmio_address;
    logic       mmio_wren;
    logic[15:0] mmio_write_data;

    logic       mmio_rsp_valid;
    logic[15:0] mmio_rsp_data;

    soc_cpu_top dut(
        .clk(clk),
        .rst_n(rst_n),

        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),

        .mem_din_ready(mem_din_ready),
        .mem_din(mem_din),

        .mem_dout_valid(mem_dout_valid),
        .mem_dout(mem_dout),


        .perf_valid(perf_valid),
        .perf_ready(perf_ready),
        .perf_address(perf_address),
        .perf_wren(perf_wren),
        .perf_write_data(perf_write_data),

        .perf_rsp_valid(perf_rsp_valid),
        .perf_rsp_data(perf_rsp_data),


        .mmio_valid(mmio_valid),
        .mmio_ready(mmio_ready),
        .mmio_address(mmio_address),
        .mmio_wren(mmio_wren),
        .mmio_write_data(mmio_write_data),

        .mmio_rsp_valid(mmio_rsp_valid),
        .mmio_rsp_data(mmio_rsp_data)
    );

    // Emulated Perifierals
    //  0x00xx  -- Console UART
    //      0x0000 : Write a character (8-bit ASCII) to stdout
    //               Writes are buffered until \n (0x0A) or 0x00 is received,
    //               then the full line is flushed to $display.
    //
    //  0x01xx  -- Adder
    //      0x0100 : Write operand A (16-bit)
    //      0x0101 : Write operand B (16-bit), triggers addition
    //      0x0102 : Read result (A + B, 16-bit)

    localparam CONSOLE_BASE = 8'h00;
    logic [7:0] console_buf [0:1024];   // line buffer, max 1024 chars
    int         console_buf_idx;

    function automatic void console_flush();
        string s;
        s = "";
        for (int i = 0; i < console_buf_idx; i++)
            s = {s, string'(console_buf[i])};
        $display("%s", s);
        console_buf_idx = 0;
    endfunction

    localparam ADDER_BASE = 8'h01;
    localparam STOPPER_BASE = 8'h02;

    logic [15:0] adder_a;
    logic [15:0] adder_result;
    logic stop;

    always_comb begin
        perf_ready = 1;
        mmio_valid = 0;
        mmio_address = 0;
        mmio_wren = 0;
        mmio_write_data = 0;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            console_buf_idx <= 0;
            adder_a         <= '0;
            adder_result    <= '0;
            perf_rsp_valid  <= 1'b0;
            perf_rsp_data   <= '0;
            stop <= 1'b0;
        end else begin
            perf_rsp_valid <= 1'b0;
            perf_rsp_data  <= '0;

            if (perf_valid) begin
                case (perf_address[15:8])

                    // --- Console ---
                    CONSOLE_BASE: begin
                        if (perf_wren) begin
                            automatic logic [7:0] ch = perf_write_data[7:0];
                            if (ch == 8'h0A) begin
                                // newline or null: flush the buffer
                                console_flush();
                            end else begin
                                console_buf[console_buf_idx] <= ch;
                                console_buf_idx <= console_buf_idx + 1;
                            end
                        end
                        // reads return 0 (no RX FIFO modelled)
                        perf_rsp_valid <= !perf_wren;
                        perf_rsp_data  <= '0;
                    end

                    // --- Adder ---
                    ADDER_BASE: begin
                        if (perf_wren) begin
                            case (perf_address[7:0])
                                8'h00: adder_a <= perf_write_data;          // load A
                                8'h01: begin                                 // load B and add
                                    adder_result <= adder_a + perf_write_data;
                                end
                                default: ;
                            endcase
                        end else begin
                            // read
                            case (perf_address[7:0])
                                8'h02: begin
                                    perf_rsp_valid <= 1'b1;
                                    perf_rsp_data  <= adder_result;
                                end
                                default: begin
                                    perf_rsp_valid <= 1'b1;
                                    perf_rsp_data  <= '0;
                                end
                            endcase
                        end
                    end

                    STOPPER_BASE: begin
                        if(perf_wren) begin
                            stop <= 1'b1;
                        end
                    end



                    default: begin
                        // unmapped peripheral: ack with zero
                        perf_rsp_valid <= !perf_wren;
                        perf_rsp_data  <= '0;
                    end
                endcase
            end
        end
    end

    // Emulated RAM
    // 128 MB (The max size supported by the cache block)
    //

    localparam RAM_WORDS = 67_108_864;
    localparam BURST_WORDS = 16;
    localparam FUZZ_RAM_READY_PERCENT = 50;

    logic[15:0] backing_ram   [0:RAM_WORDS-1];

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

    initial begin
        $readmemh(
            "tb/assets/soc_cpu_top/build/start.mem",
            backing_ram
        );
    end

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


    //
    // CPU Testing
    // Thats about it!
    initial begin
        //$dumpfile("simulation.vcd");
        //$dumpvars(0, soc_cpu_top_tb);

        // Reset sequence
        rst_n = 1'b0;
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        $display("Begin Smoke Test");

        // Run CPU for 100 cycles
        while(!stop) begin
            @(posedge clk);
        end

        $display("Smoke Test Complete");
        $display("RAM Reads : %0d", ram_read_cycles);
        $display("RAM Writes: %0d", ram_write_cycles);

        $finish;
    end

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{perf_ready, mmio_ready, mmio_rsp_valid, mmio_rsp_data};

endmodule
