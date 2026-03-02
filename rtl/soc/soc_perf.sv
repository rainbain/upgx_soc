`timescale 1ns/1ps
`default_nettype none

module soc_perf(
    input wire                      clk,
    input wire                    rst_n,

    output logic         perf_cmd_valid,
    output input         perf_cmd_ready,
    output logic          perf_cmd_wren,
    output logic[28:0] perf_cmd_address,
    output logic[31:0]    perf_cmd_data,

    output logic         perf_rsp_valid,
    output logic[31:0]    perf_rsp_data,


    output logic[3:0]           gpio_in,
    output logic[3:0]          gpio_out,
    output logic[3:0]           gpio_oe
);
    //
    // Address Decoding
    //
    logic[3:0] address_high;
    logic[24:0] address_low;

    logic address_select_gpio;

    logic address_select_invalid;

    always_comb begin
        address_high = perf_cmd_address[28:25];
        address_low  = perf_cmd_address[24:0];

        address_select_gpio = address_high == 4'd0;
        address_select_invalid = !address_select_gpio;
    end

    //
    // Peripheral Bus Signals
    //
    logic gpio_ready;
    logic gpio_valid;
    logic[31:0] gpio_read_data;


    logic       ready;
    logic[31:0] read_data;
    always_comb begin
        gpio_valid = pref_active && address_select_gpio;

        ready = gpio_ready;
        read_data = address_select_gpio ? gpio_read_data : 32'b0;
    end



    //
    // Transfers
    //

    logic pref_active;
    always @ (posedge clk) begin
        // Accept a transfer
        if(perf_cmd_valid && perf_cmd_ready) begin
            pref_active <= 1;
        end

        if(ready) begin
            pref_active <= 0;

            // Read Response
            if(!perf_cmd_wren) begin
            end
        end

        if(!rst_n) begin
            pref_active <= 0;
        end
    end

    always_comb begin
        perf_cmd_ready = !pref_active;
    end


endmodule