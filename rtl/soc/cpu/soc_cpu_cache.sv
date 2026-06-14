// Pipelined Direct Mapped 16 bit cache
// Used for CPU ICACHE and DCACHE

// CACHE OVERVIEW
// 32KB 16bit Direct Pass Cache
// 32 byte cache lines

// CACHE ADDRESS FORMAT
// TTTTTTTTTTTTTIIIIIIIIIIOOOO
// |||||||||||||||||||||||++++- Offset within the cache line (matches system burst size)
// |||||||||||||++++++++++----- Index of the TAG
// +++++++++++++--------------- Tag. Shows what address range owns this line of cache 
//
// TAG MEMORY FORMAT
// VDTTTTTTTTTTTTTT
// ||++++++++++++++- 14 Bit Tag
// |+--------------- Tag Dirty Bit
// +---------------- Tag Valid Bit
//

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_cache(
    input wire clk,
    input wire rst_n,

    input  logic       cmd_valid,
    output logic       cmd_ready,
    input  logic[31:0] cmd_address,
    input  logic       cmd_wren,
    input  logic[15:0] cmd_write_data,
    input  logic[1:0]  cmd_write_mask,

    output logic       rsp_valid,
    output logic[15:0] rsp_data,


    output logic       mem_valid,
    input  logic       mem_ready,
    output logic       mem_wren,
    output logic[25:0] mem_addr,

    input  logic       mem_din_ready,
    output logic[15:0] mem_din,

    input  logic       mem_dout_valid,
    input  logic[15:0] mem_dout,


    input  logic       mnt_valid,
    output logic       mnt_ready,
    input  logic       mnt_flush,
    input  logic[9:0]  mnt_index,


    output logic       fence
);
    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{1'b0, cmd_address[31:29], cmd_address[0]};

    //
    // Tag Memory
    // Made using BRAM blocks manually
    logic       bram_write_enable;
    logic[9:0]  bram_write_address;
    logic[15:0] bram_write_data;

    logic       bram_read_enable;
    logic[9:0]  bram_read_address;
    logic[15:0] bram_read_data;
    soc_cpu_cache_bram bram(
        .clk(clk),

        .write_enable(bram_write_enable),
        .write_address(bram_write_address),
        .write_data(bram_write_data),

        .read_enable(bram_read_enable),
        .read_address(bram_read_address),
        .read_data(bram_read_data)
    );

    //
    // Pipeline Step 1
    // Lookup Tag from memory

    // Address decoding
    logic[13:0]    cmd_addr_tag;
    logic[9:0]     cmd_addr_index;
    logic[3:0]     cmd_addr_offset;

    // Tag to data stage
    logic       ds_ready;
    logic       ds_valid;
    logic       ds_tag_valid;
    logic       ds_tag_dirty;
    logic[13:0] ds_tag;
    logic[13:0] ds_addr_tag;
    logic[9:0]  ds_index;
    logic[3:0]  ds_offset;
    logic       ds_wren;
    logic[15:0] ds_write_data;
    logic[1:0]  ds_write_mask;
    logic       ds_mnt;
    logic       ds_flush;

    // Tag writeback port (dualported)
    logic       ds_writeback_valid;
    logic       ds_writeback_tag_valid;
    logic       ds_writeback_tag_dirty;
    logic[13:0] ds_writeback_tag;
    logic[9:0]  ds_writeback_index;

    logic       writeback_hazard;
    logic[15:0] writeback_hazard_data;
    logic       writeback_hazard_valid;
    logic[15:0] wrtieback_hazard_switch;

    always_comb begin
        cmd_ready = (!ds_valid || ds_ready);
        mnt_ready = cmd_ready && !cmd_valid;

        // Address Decode
        cmd_addr_tag    = cmd_address[28:15];
        cmd_addr_index  = cmd_address[14:5];
        cmd_addr_offset = cmd_address[4:1];

        // Tag Decode
        wrtieback_hazard_switch = writeback_hazard_valid ? writeback_hazard_data : bram_read_data;
        ds_tag_valid = wrtieback_hazard_switch[15];
        ds_tag_dirty = wrtieback_hazard_switch[14];
        ds_tag       = wrtieback_hazard_switch[13:0];

        // Tag Encode
        bram_write_data[15] = ds_writeback_tag_valid;
        bram_write_data[14] = ds_writeback_tag_dirty;
        bram_write_data[13:0] = ds_writeback_tag;

        // Sime tag memory is done manually
        // Thats done here
        bram_read_address = (cmd_valid && cmd_ready) ? cmd_addr_index : mnt_index;
        bram_read_enable = (cmd_valid && cmd_ready) || (mnt_ready && mnt_valid);

        bram_write_address = ds_writeback_index;
        bram_write_enable = ds_writeback_valid;

        writeback_hazard = bram_write_address == bram_read_address && bram_write_enable;
    end

    always_ff @ (posedge clk) begin
        // This used to have seperate read and write ports
        // But to avoid a pipeline hazard on looking up a cache line
        // at the same time its written, I decited to just give writeback priority.

        // Read port / Stage
        if(cmd_valid && cmd_ready) begin
            ds_valid <= 1;
            ds_addr_tag <= cmd_addr_tag;
            ds_index <= cmd_addr_index;
            ds_offset <= cmd_addr_offset;
            ds_wren <= cmd_wren;
            ds_write_data <= cmd_write_data;
            ds_write_mask <= cmd_write_mask;
            ds_mnt <= 1'b0; // This is not a maintince call
        end else if(mnt_ready && mnt_valid) begin
            // If its a flush, send it to the next stage
            ds_valid <= 1;
            ds_index <= mnt_index;
            ds_flush <= mnt_flush;
            ds_mnt <= 1'b1;
        end else if(ds_valid && ds_ready) begin
            ds_valid <= 0;
        end

        if(bram_read_enable) begin
            writeback_hazard_valid <= 1'b0;
            if(writeback_hazard) begin
                writeback_hazard_data <= bram_write_data;
                writeback_hazard_valid <= 1'b1;
            end
        end

        if(~rst_n) begin
            ds_valid <= 0;
        end
    end

    //
    // 32 KB 16 Bit SRAM Block
    logic       sram_valid;
    logic[13:0] sram_address;
    logic[1:0]  sram_mask;
    logic       sram_wren;
    logic[15:0]  sram_read_data;
    logic[15:0]  sram_write_data;

    SB_SPRAM256KA sram(
        .ADDRESS(sram_address),
        .MASKWREN({sram_mask[1], sram_mask[1], sram_mask[0], sram_mask[0]}),
        .WREN(sram_wren),
        .CHIPSELECT(sram_valid),
        .CLOCK(clk),
        .DATAIN(sram_write_data),
        .DATAOUT(sram_read_data),
        .STANDBY(1'b0),
        .SLEEP(1'b0),
        .POWEROFF(1'b1)
    );

    //
    // Pipeline Step 2
    // Data Stage
    logic hit;
    always_comb begin
        hit = ds_tag_valid && (ds_tag == ds_addr_tag);
    end

    typedef enum logic[1:0] {
        IDLE,
        TRANSITION,
        FLUSH,
        REFILL
    } data_stage_state_t;

    data_stage_state_t state;
    data_stage_state_t next_state;

    logic[3:0] burst_counter;
    logic[3:0] burst_counter_next;

    logic       clear_dirty;
    logic       set_hit;
    logic       set_response;
    logic       reg_enable;
    logic[13:0] reg_tag;
    logic[13:0] reg_addr_tag;
    logic[9:0]  reg_index;
    logic[3:0]  reg_offset;
    logic       reg_dirty;
    logic       reg_hit;
    logic[1:0]  reg_write_mask;
    logic       reg_wren;
    logic[15:0] reg_write_data;
    logic       reg_mnt;

    always_ff @( posedge clk ) begin
        state <= next_state;
        burst_counter <= burst_counter_next;

        if(reg_enable) begin
            reg_tag <= ds_tag;
            reg_addr_tag <= ds_addr_tag;
            reg_index <= ds_index;
            reg_offset <= ds_offset;
            reg_dirty <= ds_tag_dirty;
            reg_hit <= hit;
            reg_write_mask <= ds_write_mask;
            reg_wren <= ds_wren;
            reg_write_data <= ds_write_data;
            reg_mnt <= ds_mnt;
        end

        if(clear_dirty) begin
            reg_dirty <= 0;
        end

        if(set_hit) begin
            reg_hit <= 1;
        end

        rsp_valid <= 0;
        if(set_response) begin
            rsp_valid <= 1;
        end

        if(!rst_n) begin
            state <= IDLE;
        end
    end

    always_comb begin
        // Default
        burst_counter_next = burst_counter;
        next_state = state;
        ds_ready = 0;
        sram_valid = 0;
        sram_mask = ds_write_mask;
        sram_wren = ds_wren;
        sram_write_data = ds_write_data;
        sram_address = {ds_index, ds_offset};
        mem_valid = 0;
        mem_wren = 0;
        mem_addr = {2'b0, reg_tag, reg_index};
        reg_enable = 0;
        clear_dirty = 0;
        set_hit = 0;
        ds_writeback_valid = 0;
        ds_writeback_tag_valid = 1;
        ds_writeback_tag_dirty = 0;
        ds_writeback_tag = ds_addr_tag;
        ds_writeback_index = ds_index;
        set_response = 1'b0;

        case (state)
            IDLE: begin
                burst_counter_next = 0;
                ds_ready = 1;

                if(ds_mnt && ds_valid) begin
                    // Maintince request
                    if(!ds_flush) begin
                        // If its just a invalidate,
                        // Then we need to clear the tag
                        ds_writeback_tag_valid = 0;
                        ds_writeback_valid = 1;
                    end else begin
                        // only do this if its valid and dirty to begin with
                        if(ds_tag_valid && ds_tag_dirty) begin
                            // If its a flush, then
                            // we need to remove the dirty flag
                            ds_writeback_valid = 1;
                            ds_writeback_tag = ds_tag;

                            // Now enter the flush state
                            next_state = TRANSITION;
                            reg_enable = 1;
                        end
                    end
                end else begin
                    if(hit && ds_valid) begin
                        // Accept transfers into SRAM on hit
                        sram_valid = 1'b1;
                        sram_mask = ds_write_mask;
                        sram_wren = ds_wren;
                        sram_write_data = ds_write_data;
                        set_response = !ds_wren;

                        // If write, mark line as dirty
                        ds_writeback_valid = ds_wren;
                        ds_writeback_tag_dirty = ds_wren;
                    end else if(ds_valid) begin
                        if(ds_valid) begin
                            // Save the transaction
                            reg_enable = 1;
                            next_state = TRANSITION;

                            // Line is about to become fresh, mark that so future request assume that
                            ds_writeback_valid = 1;
                            ds_writeback_tag_dirty = ds_wren;
                        end
                    end
                end
            end

            TRANSITION: begin
                // The (!reg_hit && !reg_mnt) skips refill on flush maintince
                if(reg_dirty || (!reg_hit && !reg_mnt)) begin
                    // Go into flush/refill condition
                    mem_valid = 1;
                    mem_wren = reg_dirty; // Flush

                    if(mem_ready) begin
                        if(reg_dirty) begin
                            next_state = FLUSH;
                            mem_addr = {2'b0, reg_tag, reg_index}; // Use old address to flush

                            // Prefetch
                            burst_counter_next = burst_counter + 1;
                            sram_address = {reg_index, burst_counter};
                            sram_valid = 1;
                            sram_wren = 0;

                        end else begin
                            next_state = REFILL; // Use new address to refill
                            mem_addr = {2'b0, reg_addr_tag, reg_index};
                        end
                    end
                end else begin
                    // Respond and idle
                    sram_valid = !reg_mnt;
                    sram_mask = reg_write_mask;
                    sram_wren = reg_wren;
                    sram_write_data = reg_write_data;
                    sram_address = {reg_index, reg_offset};
                    set_response = !reg_wren;

                    next_state = IDLE;
                end
            end

            FLUSH: begin
                sram_valid = mem_din_ready;
                sram_wren = 0;
                sram_address = {reg_index, burst_counter};

                if(mem_din_ready) begin
                    burst_counter_next = burst_counter + 1;
                    if(burst_counter == 15) begin
                        next_state = TRANSITION;
                        clear_dirty = 1;
                    end
                end
            end

            REFILL: begin
                sram_valid = mem_dout_valid;
                sram_wren = 1;
                sram_mask = 2'b11;
                sram_address = {reg_index, burst_counter};
                sram_write_data = mem_dout;

                if(mem_dout_valid) begin
                    burst_counter_next = burst_counter + 1;
                    if(burst_counter == 15) begin
                        next_state = TRANSITION;
                        set_hit = 1;
                    end
                end
            end
        endcase

        rsp_data = sram_read_data;
        mem_din = sram_read_data;
    end

    // Fence logic
    // Used to wait for outgoing cache transfers to finish up before
    // Moving to a different bus
    always_comb begin
        fence = ds_valid || ((state != IDLE) && !reg_wren);
    end

endmodule
