`timescale 1ns/1ps
`default_nettype none

module soc_cpu(
    input wire                      clk,
    input wire                    rst_n,

    output logic         perf_cmd_valid,
    input  logic         perf_cmd_ready,
    output logic          perf_cmd_wren,
    output logic[28:0] perf_cmd_address,
    output logic[31:0]    perf_cmd_data,
    
    input logic           perf_rsp_valid,
    input logic[31:0]     perf_rsp_data,


    output logic          mem_cmd_valid,
    input  logic          mem_cmd_ready,
    output logic           mem_cmd_wren,
    output logic[25:0]     mem_cmd_addr,

    output logic[15:0]          mem_din,
    input  logic          mem_din_ready,

    input  logic[15:0]         mem_dout,
    input  logic         mem_dout_valid,

    input  logic       mnt_cmd_valid,
    output logic       mnt_cmd_ready,
    input  logic[2:0]  mnt_cmd_index,
    input  logic       mnt_cmd_flush
);
    //
    // VexRISCV CPU Core
    //

    logic         iBus_cmd_valid;
    logic         iBus_cmd_ready;
    logic [31:0]  iBus_cmd_payload_pc;
    logic         iBus_rsp_valid;
    logic [31:0]  iBus_rsp_payload_inst;
    logic         dBus_cmd_valid;
    logic         dBus_cmd_ready;
    logic         dBus_cmd_payload_wr;
    logic [3:0]   dBus_cmd_payload_mask;
    logic [31:0]  dBus_cmd_payload_address;
    logic [31:0]  dBus_cmd_payload_data;
    logic [1:0]   dBus_cmd_payload_size;
    logic         dBus_rsp_ready;
    logic [31:0]  dBus_rsp_data;

    logic          iBus_rsp_payload_error = 0;
    logic          dBus_rsp_error         = 0;

    logic          timerInterrupt         = 0;
    logic          externalInterrupt      = 0;
    logic          softwareInterrupt      = 0;

    VexRiscv vexriscv(
        .clk(clk),
        .reset(!rst_n),


        .iBus_cmd_valid(iBus_cmd_valid),
        .iBus_cmd_ready(iBus_cmd_ready),
        .iBus_cmd_payload_pc(iBus_cmd_payload_pc),
        .iBus_rsp_valid(iBus_rsp_valid),
        .iBus_rsp_payload_error(iBus_rsp_payload_error),
        .iBus_rsp_payload_inst(iBus_rsp_payload_inst),
        .timerInterrupt(timerInterrupt),
        .externalInterrupt(externalInterrupt),
        .softwareInterrupt(softwareInterrupt),
        .dBus_cmd_valid(dBus_cmd_valid),
        .dBus_cmd_ready(dBus_cmd_ready),
        .dBus_cmd_payload_wr(dBus_cmd_payload_wr),
        .dBus_cmd_payload_mask(dBus_cmd_payload_mask),
        .dBus_cmd_payload_address(dBus_cmd_payload_address),
        .dBus_cmd_payload_data(dBus_cmd_payload_data),
        .dBus_cmd_payload_size(dBus_cmd_payload_size),
        .dBus_rsp_ready(dBus_rsp_ready),
        .dBus_rsp_error(dBus_rsp_error),
        .dBus_rsp_data(dBus_rsp_data)
    );

    //
    // CPU Cache
    //

    logic       cache_cmd_valid;
    logic       cache_cmd_ready;
    logic       cache_cmd_wren;
    logic[28:0] cache_cmd_address;
    logic[31:0] cache_cmd_data;
    logic[3:0]  cache_cmd_mask;

    logic       cache_rsp_valid;
    logic[31:0] cache_rsp_data;

    soc_cpu_cache cache(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(cache_cmd_valid),
        .cmd_ready(cache_cmd_ready),
        .cmd_wren(cache_cmd_wren),
        .cmd_address(cache_cmd_address),
        .cmd_data(cache_cmd_data),
        .cmd_mask(cache_cmd_mask),

        .rsp_valid(cache_rsp_valid),
        .rsp_data(cache_rsp_data),

        .mem_cmd_valid(mem_cmd_valid),
        .mem_cmd_ready(mem_cmd_ready),
        .mem_cmd_wren(mem_cmd_wren),
        .mem_cmd_addr(mem_cmd_addr),
        
        .mem_din(mem_din),
        .mem_din_ready(mem_din_ready),

        .mem_dout(mem_dout),
        .mem_dout_valid(mem_dout_valid),

        .mnt_cmd_valid(mnt_cmd_valid),
        .mnt_cmd_ready(mnt_cmd_ready),
        .mnt_cmd_index(mnt_cmd_index),
        .mnt_cmd_flush(mnt_cmd_flush)
    );

    //
    // Bus Routing
    //
    logic perf_select;
    logic cache_select;

    always_comb begin
        perf_select = bus_cmd_addr[31];
        cache_select = !bus_cmd_addr[31];

        perf_cmd_valid = bus_cmd_valid & perf_select;
        perf_cmd_wren = bus_cmd_wren;
        perf_cmd_address = bus_cmd_addr[30:2];
        perf_cmd_data = bus_cmd_data;

        cache_cmd_valid = bus_cmd_valid & cache_select;
        cache_cmd_wren = bus_cmd_wren;
        cache_cmd_address = bus_cmd_addr[30:2];
        cache_cmd_data = bus_cmd_data;
        cache_cmd_mask = bus_cmd_mask;

        bus_cmd_ready = perf_select ? perf_cmd_ready : cache_cmd_ready;

        bus_rsp_valid = perf_rsp_valid | cache_rsp_valid;
        bus_rsp_data = perf_select ? perf_rsp_data : cache_rsp_data;
    end

    // Arbitrate VexRISCV iBus and dBus into bus
    // Also, hold bus stable during transactions
    // 
    // Note: iBus_cmd_valid combinationally depends on dBus_cmd_valid
    // So in order to combinationally arbitrate, dBus must have priority to
    // avoid combinational loop.s
    logic       bus_cmd_valid;
    logic       bus_cmd_ready;
    logic[31:0] bus_cmd_addr;
    logic       bus_cmd_wren;
    logic[3:0]  bus_cmd_mask;
    logic[31:0] bus_cmd_data;

    logic       bus_rsp_valid;
    logic[31:0] bus_rsp_data;

    logic dBus_active, iBus_active;
    always @ (posedge clk) begin
        // Accept Transfers, Address decode
        if(dBus_cmd_valid && dBus_cmd_ready) begin
            dBus_active <= 1;
            bus_cmd_valid <= 1;
            bus_cmd_addr <= dBus_cmd_payload_address;
            bus_cmd_wren <= dBus_cmd_payload_wr;
            bus_cmd_mask <= dBus_cmd_payload_mask;
            bus_cmd_data <= dBus_cmd_payload_data;
        end else if(iBus_cmd_valid && iBus_cmd_ready) begin
            iBus_active <= 1;
            bus_cmd_valid <= 1;
            bus_cmd_addr <= iBus_cmd_payload_pc;
            bus_cmd_wren <= 0;
        end

        // Peripheral or Cache Accepts Transfer.
        if(bus_cmd_ready && bus_cmd_valid) begin
            bus_cmd_valid <= 0;

            // If not expecting a response, thats end of transfer
            if(bus_cmd_wren) begin
                iBus_active <= 0;
                dBus_active <= 0;
            end
        end

        // Transfer response handshake
        if(iBus_rsp_valid) begin
            iBus_active <= 0;
        end

        if(dBus_rsp_ready) begin
            dBus_active <= 0;
        end

        if(!rst_n) begin
            bus_cmd_valid <= 0;
            iBus_active <= 0;
            dBus_active <= 0;
        end
    end

    logic idle;
    always_comb begin
        dBus_rsp_ready = bus_rsp_valid && dBus_active;
        iBus_rsp_valid = bus_rsp_valid && iBus_active;

        idle = !dBus_active && !iBus_active;
        dBus_cmd_ready = idle;
        iBus_cmd_ready = idle && !dBus_cmd_valid;

        iBus_rsp_payload_inst = bus_rsp_data;
        dBus_rsp_data = bus_rsp_data;
    end
endmodule