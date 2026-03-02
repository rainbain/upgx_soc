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
    input  logic       mem_dout_valid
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

    cache_tag_entry_t   tag_store[0:7];
    logic[31:0]       cache_store[0:7][0:7];

    //
    // Cache Controller
    //
    logic transfer_active;
    logic cache_force_lookup;
    logic cache_flush;
    logic cache_refill;
    logic[3:0] maintenance_counter;
    logic memory_active;
    logic mem_din_valid;

    logic[31:0] lookup_data;
    cache_tag_entry_t lookup_tag;
    logic lookup_tag_hit;

    always_comb begin
        cmd_ready = ~transfer_active;

        // Cache hit or miss?
        lookup_tag_hit = lookup_tag.valid && (lookup_tag.tag == cmd_addr_tag);

        // Refill in the event we missed
        cache_refill = !lookup_tag_hit && transfer_active;

        // Flush in the event were about to refill and our line is dirty
        cache_flush = cache_refill && lookup_tag.dirty;

        // Response following cache lookup
        rsp_data = lookup_data;
        rsp_valid = !cmd_wren && lookup_tag_hit && transfer_active;


        // Memory port gets the current cache line
        mem_cmd_addr = {cache_flush ? lookup_tag.tag : cmd_addr_tag, cmd_addr_index};
        mem_cmd_valid = (cache_refill || cache_flush) && !cache_force_lookup && !memory_active;
        mem_cmd_wren = cache_flush;
    end

    always @ (posedge clk) begin
        // Accept Transfer
        if((cmd_ready && cmd_valid) || cache_force_lookup) begin
            // Lookup value from cache
            if(!cmd_wren)
                lookup_data <= cache_store[cmd_addr_index][cmd_addr_offset];
            
            lookup_tag <= tag_store[cmd_addr_index];
            transfer_active <= 1;
            cache_force_lookup <= 0;
        end

        // End transaction when cache is hit
        if(lookup_tag_hit && transfer_active) begin
            // Write data if needed
            if(cmd_wren) begin
                // Mark line dirty if needed
                tag_store[cmd_addr_index].valid <= lookup_tag.valid;
                tag_store[cmd_addr_index].dirty <= 1'b1;
                tag_store[cmd_addr_index].tag   <= lookup_tag.tag;
                if(cmd_mask[3]) cache_store[cmd_addr_index][cmd_addr_offset][31:24] <= cmd_data[31:24];
                if(cmd_mask[2]) cache_store[cmd_addr_index][cmd_addr_offset][23:16] <= cmd_data[23:16];
                if(cmd_mask[1]) cache_store[cmd_addr_index][cmd_addr_offset][15:8] <= cmd_data[15:8];
                if(cmd_mask[0]) cache_store[cmd_addr_index][cmd_addr_offset][7:0] <= cmd_data[7:0];
            end

            transfer_active <= 0;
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
            if(maintenance_counter[0])
                mem_din <= cache_store[cmd_addr_index][maintenance_counter[3:1]][15:0];
            else
                mem_din <= cache_store[cmd_addr_index][maintenance_counter[3:1]][31:16];

            // Flush compleat
            if(maintenance_counter == 0 && mem_din_valid) begin
                // Clear dirty flag
                lookup_tag.dirty <= 0;
                memory_active <= 0;
            end

            maintenance_counter <= maintenance_counter + 1;

            mem_din_valid <= 1;
        end

        // Next Incoming
        if(mem_dout_valid & cache_refill) begin
            if(maintenance_counter[0])
                cache_store[cmd_addr_index][maintenance_counter[3:1]][15:0] <= mem_dout;
            else
                cache_store[cmd_addr_index][maintenance_counter[3:1]][31:16] <= mem_dout;
            
            // Refill Compleat
            if(maintenance_counter == 15) begin
                // Own new tag
                tag_store[cmd_addr_index].valid <= 1'b1;
                tag_store[cmd_addr_index].dirty <= 1'b0;
                tag_store[cmd_addr_index].tag   <= cmd_addr_tag;

                // Lookup new tag
                cache_force_lookup <= 1;
                memory_active <= 0;
            end

            maintenance_counter <= maintenance_counter + 1;
        end

        if(!rst_n) begin
            transfer_active <= 0;
            cache_force_lookup <= 0;
            memory_active <= 0;

            tag_store[0] <= 0;
            tag_store[1] <= 0;
            tag_store[2] <= 0;
            tag_store[3] <= 0;
            tag_store[4] <= 0;
            tag_store[5] <= 0;
            tag_store[6] <= 0;
            tag_store[7] <= 0;
        end
    end

endmodule
