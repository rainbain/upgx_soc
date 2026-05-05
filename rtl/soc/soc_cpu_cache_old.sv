`timescale 1ns/1ps
`default_nettype none

// IMPORTANT NOTES:
// Host should hold cmd_wren, cmd_address, cmd_data and cmd_mask valid during the duration of the transaction.
// Cache may not hold cmd_wren, cmd_addr, cmd_din valid during the duration of the transaction.

module soc_cpu_cache(
    input wire clk,
    input wire rst_n,

    input  logic       cmd_valid,
    output logic       cmd_ready,
    input  logic       cmd_wren,
    input  logic[28:0] cmd_address,
    input  logic[31:0] cmd_data,
    input  logic[3:0]  cmd_mask,

    output logic       rsp_valid,
    output logic[31:0] rsp_data,

    output logic       mem_cmd_valid,
    input  logic       mem_cmd_ready,
    output logic       mem_cmd_wren,
    output logic[25:0] mem_cmd_addr,

    output logic[15:0] mem_din,
    input  logic       mem_din_ready,

    input  logic[15:0] mem_dout,
    input  logic       mem_dout_valid,

    input  logic       mnt_cmd_valid,
    output logic       mnt_cmd_ready,
    input  logic[2:0]  mnt_cmd_index,
    input  logic       mnt_cmd_flush
);

    //
    // Cache Addressing
    //
    logic[2:0]  cmd_addr_offset;
    logic[2:0]  cmd_addr_index;
    logic[22:0] cmd_addr_tag;

    always_comb begin
        {cmd_addr_tag, cmd_addr_index, cmd_addr_offset} = cmd_address;
    end

    //
    // Cache Memory
    //
    typedef struct packed {
        logic       valid;
        logic       dirty;
        logic[22:0] tag;
    } cache_tag_entry_t;

    logic[24:0]       tag_store[0:7];
    logic[31:0]       cache_store[0:63];

    //
    // Cache Controller
    //
    logic       cmd_wren_store;
    logic[2:0]  cmd_addr_offset_store;
    logic[2:0]  cmd_addr_index_store;
    logic[22:0] cmd_addr_tag_store;
    logic[31:0] cmd_data_store;
    logic[3:0]  cmd_mask_store;

    logic command_active;
    logic transfer_active;
    logic cache_lookup;
    logic cache_flush;
    logic cache_refill;
    logic[3:0] maintenance_counter;
    logic memory_active;
    logic mem_din_valid;

    logic[31:0] lookup_data;
    cache_tag_entry_t lookup_tag;
    logic lookup_tag_hit;

    logic mnt_invalidate;

    always_comb begin
        cmd_ready = ~command_active;

        // Cache hit or miss?
        lookup_tag_hit = lookup_tag.valid && (lookup_tag.tag == cmd_addr_tag_store);

        // Refill in the event we missed
        cache_refill = (!lookup_tag_hit && transfer_active) || mnt_invalidate;

        // Flush in the event were about to refill and our line is dirty
        cache_flush = (cache_refill && lookup_tag.dirty);

        // Response following cache lookup
        rsp_data = lookup_data;
        rsp_valid = !cmd_wren_store && lookup_tag_hit && transfer_active;


        // Memory port gets the current cache line
        mem_cmd_addr = {cache_flush ? lookup_tag.tag : cmd_addr_tag_store, cmd_addr_index_store};
        mem_cmd_valid = (cache_refill || cache_flush) && !cache_lookup && !memory_active;
        mem_cmd_wren = cache_flush;

        // Maintince
        mnt_cmd_ready = !cmd_valid && !command_active;
    end

    always @ (posedge clk) begin
        // Accept Transfer
        if(cmd_ready && cmd_valid) begin
            cmd_wren_store <= cmd_wren;
            cmd_addr_offset_store <= cmd_addr_offset;
            cmd_addr_index_store <= cmd_addr_index;
            cmd_addr_tag_store <= cmd_addr_tag;
            cmd_data_store <= cmd_data;
            cmd_mask_store <= cmd_mask;
            cache_lookup <= 1;
            command_active <= 1;
        end

        // Accept maintance command
        if(mnt_cmd_ready && mnt_cmd_valid) begin
            command_active <= 1;
            cmd_addr_index_store <= mnt_cmd_index;
            mnt_invalidate <= 1;
            lookup_tag.dirty <= mnt_cmd_flush;
        end

        // Accept Transfer
        if(cache_lookup) begin
            // Lookup value from cache
            if(!cmd_wren_store)
                lookup_data <= cache_store[{cmd_addr_index_store, cmd_addr_offset_store}];
            
            lookup_tag <= tag_store[cmd_addr_index_store];
            transfer_active <= 1;
            cache_lookup <= 0;
        end

        // End transaction when cache is hit
        if(lookup_tag_hit && transfer_active) begin
            // Write data if needed
            if(cmd_wren_store) begin
                // Mark line dirty if needed
                tag_store[cmd_addr_index_store] <= {
                    lookup_tag.valid, // Valid
                    1'b1,             // Dirty
                    lookup_tag.tag    // Tag
                };
                cache_store[{cmd_addr_index_store, cmd_addr_offset_store}] <= cmd_data_store;
                //if(cmd_mask_store[3]) cache_store[cmd_addr_index_store][cmd_addr_offset_store][31:24] <= cmd_data_store[31:24];
                //if(cmd_mask_store[2]) cache_store[cmd_addr_index_store][cmd_addr_offset_store][23:16] <= cmd_data_store[23:16];
                //if(cmd_mask_store[1]) cache_store[cmd_addr_index_store][cmd_addr_offset_store][15:8] <= cmd_data_store[15:8];
                //if(cmd_mask_store[0]) cache_store[cmd_addr_index_store][cmd_addr_offset_store][7:0] <= cmd_data_store[7:0];
            end

            transfer_active <= 0;
            command_active <= 0;
        end

        // Accept beginning of flush/refill
        if(mem_cmd_valid && mem_cmd_ready) begin
            // If this is a write, send the first byte
            maintenance_counter <= 0;
            memory_active <= 1;
            mem_din_valid <= 0;
        end

        // Send outgoing, valid use to send first transfer
        if((!mem_din_valid || mem_din_ready) & cache_flush) begin
            //if(maintenance_counter[0])
                //mem_din <= cache_store[{cmd_addr_index_store, maintenance_counter[3:1]}];
            //else
                //mem_din <= cache_store[{cmd_addr_index_store, maintenance_counter[3:1]}];

            // Flush compleat
            if(maintenance_counter == 0 && mem_din_valid) begin
                // Clear dirty flag
                lookup_tag.dirty <= 0;
                memory_active <= 0;
                mnt_invalidate <= 0;

                // If maintence, were done
                if(mnt_invalidate)
                    command_active <= 0;
            end

            maintenance_counter <= maintenance_counter + 1;

            mem_din_valid <= 1;
        end

        // Next Incoming
        if(mem_dout_valid & cache_refill) begin
            if(maintenance_counter[0])
                cache_store[{cmd_addr_index_store, maintenance_counter[3:1]}] <= {mem_dout, 16'h0};
            //else
            //    cache_store[cmd_addr_index_store][maintenance_counter[3:1]][31:16] <= mem_dout;
            
            // Refill Compleat
            if(maintenance_counter == 15) begin
                // Own new tag
                // In the case of cache maintnece, ignore setting the new tag.
                if(!mnt_invalidate) begin
                    tag_store[cmd_addr_index_store] <= {
                        1'b1,              // Valid
                        1'b0,              // Dirty
                        cmd_addr_tag_store // Tag
                    };
                end

                // Lookup new tag
                cache_lookup <= 1;
                memory_active <= 0;
                mnt_invalidate <= 0;

                // If maintence, were done
                if(mnt_invalidate)
                    command_active <= 0;
            end

            maintenance_counter <= maintenance_counter + 1;
        end

        if(!rst_n) begin
            transfer_active <= 0;
            cache_lookup <= 0;
            memory_active <= 0;
            command_active <= 0;
            mnt_invalidate <= 0;
        end
    end

    initial begin
        tag_store[0] = 0;
        tag_store[1] = 0;
        tag_store[2] = 0;
        tag_store[3] = 0;
        tag_store[4] = 0;
        tag_store[5] = 0;
        tag_store[6] = 0;
        tag_store[7] = 0;
    end

endmodule
