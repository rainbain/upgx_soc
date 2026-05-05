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

// Memory High Level
// The Cache Is broken into 3 parts.
// # Tag Array (TA)
// Looks up tags from an address, and tells you if its a hit, valid, or dirty
// Also handles tag writeback
//
// # Memory Controller (MC)
// Handles memory and the SRAM
// Can read and write from SRAM
// Can flush or refill SRAM from external memory
//
// # Cache Controller (CC)
// Generates control signals for the cache.
// Main FSM
//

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
    input  logic[15:0] mem_dout
);
    //
    // Tag Array Block (TA)
    //
    module cache_ta(
        input wire clk,

        input  logic       read_enable,
        input  logic[9:0]  read_index,
        output logic       read_tag_valid,
        output logic       read_tag_dirty,
        output logic[13:0] read_tag_value,

        input  logic       write_enable,
        input  logic[9:0]  write_index,
        input  logic       write_tag_valid,
        input  logic       write_tag_dirty,
        input  logic[13:0] write_tag_value
    );
        reg[15:0] tag_memory[0:1023];

        // Serialization / Deserialization
        logic[15:0] read_value;
        logic[15:0] write_value;

        always_comb begin
            read_tag_valid = read_value[15];
            read_tag_dirty = read_value[14];
            read_tag_value = read_value[13:0];

            write_value[15] = write_tag_valid;
            write_value[14] = write_tag_dirty;
            write_value[13:0] = write_tag_value;
        end

        // Read and Write Port
        always_ff (@ posedge clk) begin
            if(read_enable) begin
                read_value <= tag_memory[read_index];
            end

            if(write_enable) begin
                tag_memory[write_index] <= write_value;
            end
        end
    endmodule

    //
    // Memory Controller (MC)
    //
    module cache_mc(
        input wire clk,
        input wire rst_n,

        input  logic       cmd_valid,
        output logic       cmd_ready,
        input  logic[27:0] cmd_address,
        input  logic       cmd_write,
        input  logic[15:0] cmd_write_data,
        input  logic[1:0]  cmd_write_mask,
        input  logic       cmd_read,
        input  logic       cmd_flush,
        input  logic       cmd_refill,

        output logic[15:0] read_data,
        output logic       read_data_valid,


        output logic       mem_valid,
        input  logic       mem_ready,
        output logic       mem_wren,
        output logic[25:0] mem_addr,

        input  logic       mem_din_ready,
        output logic[15:0] mem_din,

        input  logic       mem_dout_valid,
        input  logic[15:0] mem_dout
    );
        //
        // SRAM Block
        //
        logic       sram_valid;
        logic[9:0]  sram_address_high;
        logic[3:0]  sram_address_low;
        logic[1:0]  sram_mask;
        logic       sram_wren;
        wire[15:0]  sram_read_data;
        wire[15:0]  sram_write_data;

        SB_SPRAM256KA sram(
            .ADDRESS({sram_address_high, sram_address_low}),
            .MASKWREN({sram_mask[1], sram_mask[1], sram_mask[0], sram_mask[0]}),
            .WREN(sram_wren),
            .CHIPSELECT(sram_valid),
            .CLOCK(clk),
            .DATAIN(sram_write_data),
            .DATAOUT(sram_read_data),
            .STANDBY(1'b0),
            .SLEEP(1'b0),
            .POWEROFF(1'b0)
        );

        //
        // Control Logic
        //
        logic busy;
        logic[9:0] burst_address;
        logic[3:0] burst_counter;
        logic flushing;

        logic burst_counter_tick;
        logic read_data_valid_gen;

        always_ff @( posedge clk ) begin
            // Accept Job
            if(cmd_ready && cmd_read) begin
                flushing <= cmd_flush;
                busy <= cmd_flush || cmd_refill;
            end 

            // Burst counter
            if(burst_counter_tick) begin
                burst_counter <= burst_counter + 1;
                if(burst_counter == 15) begin
                    busy <= 0;
                end
            end

            // Capture Read Ready
            read_data_valid <= read_data_valid_gen;

            if(!rst_n) begin
                busy <= 1'b0;
            end
        end

        always_comb begin
            cmd_ready = !busy;

            mem_dout = sram_read_data;
            read_data = sram_read_data;

            burst_counter_tick = 1'b0;
            read_data_valid_gen = 1'b0;

            // When not busy the SRAM just serves the cpu memory interface
            if(!busy) begin
                if(cmd_read) begin
                    sram_valid = cmd_valid;
                    sram_wren = 1'b0;
                    sram_address_low = cmd_address[3:0];
                    read_data_valid_gen = 1;
                end else if(cmd_write) begin
                    sram_valid = cmd_valid;
                    sram_wren = 1'b1;
                    sram_address_low = cmd_address[3:0];
                end else if(cmd_flush) begin
                    // Begin the SRAM prefetch
                    sram_valid = cmd_valid;
                    sram_wren = 1'b0;
                    sram_address_low = burst_counter;
                    burst_counter_tick = 1;
                end

                sram_address_high = cmd_address[13:4];
                sram_write_data = cmd_write_data;
                sram_mask = cmd_write_mask;
            end else begin
                sram_address_high = burst_address;
                sram_address_low = burst_counter;
                sram_mask = 2'b11;
                sram_write_data = mem_dout;

                // In this mode, the SRAM will read or write every memory cycle
                if(flushing) begin
                    sram_wren = 1'b0;
                    sram_valid = mem_din_ready;
                    burst_counter_tick = mem_din_ready;
                end else begin
                    sram_wren = 1'b1;
                    sram_valid = mem_dout_valid;
                    burst_counter_tick = mem_dout_valid;
                end
            end
        end

    endmodule


    //
    // Instances
    //

    logic       ta_read_enable;
    logic[9:0]  ta_read_index;
    logic       ta_read_tag_valid;
    logic       ta_read_tag_dirty;
    logic[13:0] ta_read_tag_value;

    logic       ta_write_enable;
    logic[9:0]  ta_write_index;
    logic       ta_write_tag_valid;
    logic       ta_write_tag_dirty;
    logic[13:0] ta_write_tag_value;

    cache_ta ta(
        .clk(clk),

        .read_enable(ta_read_enable),
        .read_index(ta_read_index),
        .read_tag_valid(ta_read_tag_valid),
        .read_tag_dirty(ta_read_tag_dirty),
        .read_tag_value(ta_read_tag_value),

        .write_enable(ta_write_enable),
        .write_index(ta_write_index),
        .write_tag_valid(ta_write_tag_valid),
        .write_tag_dirty(ta_write_tag_dirty),
        .write_tag_value(ta_write_tag_value)
    );

    logic       mc_cmd_valid;
    logic       mc_cmd_ready;
    logic[27:0] mc_cmd_address;
    logic       mc_cmd_write;
    logic[15:0] mc_cmd_write_data;
    logic[1:0]  mc_cmd_write_mask;
    logic       mc_cmd_read;
    logic       mc_cmd_flush;
    logic       mc_cmd_refill;

    logic[15:0] mc_read_data;
    logic       mc_read_data_valid;

    cache_mc mc(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(mc_cmd_valid),
        .cmd_ready(mc_cmd_ready),
        .cmd_address(mc_cmd_address),
        .cmd_write(mc_cmd_write),
        .cmd_write_data(mc_cmd_write_data),
        .cmd_write_mask(mc_cmd_write_mask),
        .cmd_read(mc_cmd_read),
        .cmd_flush(mc_cmd_flush),
        .cmd_refill(mc_cmd_refill),

        .read_data(mc_read_data),
        .read_data_valid(mc_read_data_valid),

        .mem_valid(mem_valid),
        .mem_ready(mem_ready),
        .mem_wren(mem_wren),
        .mem_addr(mem_addr),
        
        .mem_din_ready(mem_din_ready),
        .mem_din(mem_din),

        .mem_dout_valid(mem_dout_valid),
        .mem_dout(mem_dout)
    );

    //
    // Cache Controller (CC)
    //

    typedef enum logic[1:0] {
        IDLE,
        FLUSH,
        REFILL
    } stage_t;

    stage_t state;
    stage_t state_next;

    always @ (posedge clk) begin
        if(!rst_n) begin
            state <= IDLE;
        end
    end

    logic hit = (ta_read_tag_value == cmd_address[27:15]) && ta_read_tag_valid;

    always_comb begin
        cmd_ready = 1'b0;
        ta_read_enable = 1'b0;
        ta_read_index = cmd_address[14:5];
        ta_write_enable = 1'b0;

        mc_cmd_valid = 1'b0;
        mc_cmd_address = cmd_address[28:1];
        mc_cmd_write = 1'b0;
        mc_cmd_read = 1'b0;
        mc_cmd_flush = 1'b0;
        mc_cmd_refill = 1'b0;

        case(state)
            IDLE: begin
                if(cmd_valid) begin
                    // Read the tag
                    ta_read_enable = 1'b1;

                    // Speculative Lookup for reads
                    if(!cmd_wren) begin
                        mc_cmd_valid = 1'b1;
                        mc_cmd_read = 1'b1;
                    end
                end

                if(cmd_wren) begin
                    // Always Ready
                    cmd_ready = 1'b1;

                    if(cmd_valid) begin
                    end
                end else begin
                    // Ready when SRAM is
                    cmd_ready = mc_cmd_ready & hit;
                end
            end
        endcase
    end

endmodule
