`timescale 1ns/1ps

module soc_cpu(
    input wire     clk,
    input wire   rst_n,

    output logic             valid, // Request on Bus Valid
    input  logic             ready, // Response valid
    output logic              wren, // Write Enable
    output logic[31:0]     address,
    output logic[31:0]  write_data,
    output logic[3:0]   write_mask,
    input  logic[31:0]   read_data
);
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
        .dBus_rsp_data(dBus_rsp_data),
        .clk(clk),
        .reset(!rst_n)
    );

    // Arbitrate the VexRISCV iBus and dBus
    // onto the systems temporary primitive bus.
    //
    // Note: iBus_cmd_valid combinationally depends on dBus_cmd_valid
    // So in order to combinationally arbitrate, dBus must have priority to
    // avoid combinational loop.s

    logic dbus_active, ibus_active;
    always_ff @(posedge clk) begin
        // Accept Transfers
        if(iBus_cmd_valid & iBus_cmd_ready) begin
            ibus_active <= 1;
            address <= iBus_cmd_payload_pc;
            wren <= 0;
        end else if(dBus_cmd_valid & dBus_cmd_ready) begin
            dbus_active <= 1;
            address <= dBus_cmd_payload_address;
            wren <= dBus_cmd_payload_wr;
            write_mask <= dBus_cmd_payload_mask;
            write_data <= dBus_cmd_payload_data;
        end

        // Transfer response handshakes
        if(iBus_rsp_valid) begin
            ibus_active <= 0;
        end

        if(dBus_rsp_ready) begin
            dbus_active <= 0;
        end

        if(!rst_n) begin
            ibus_active <= 0;
            dbus_active <= 0;
        end
    end

    logic idle;
    always_comb begin
        idle = !dbus_active && !ibus_active;
        valid = ibus_active || dbus_active;

        // Bus command ready
        iBus_cmd_ready = idle & iBus_cmd_valid & !dBus_cmd_valid;
        dBus_cmd_ready = idle & dBus_cmd_valid;

        // Bus response
        iBus_rsp_valid = ibus_active & ready;
        dBus_rsp_ready = dbus_active & ready;

        iBus_rsp_payload_inst = read_data;
        dBus_rsp_data         = read_data;
    end

endmodule