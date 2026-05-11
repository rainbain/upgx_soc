// Implements a 1024x16 memory using 4 BRAM blocks for cache TAG memory.

`timescale 1ns/1ps
`default_nettype none

module soc_cpu_cache_bram(
    input  wire        clk,

    input  logic       write_enable,
    input  logic[9:0]  write_address,
    input  logic[15:0] write_data,

    input  logic       read_enable,
    input  logic[9:0]  read_address,
    output logic[15:0] read_data
);
    //
    // Muxing
    logic w_b0_switch;
    logic w_b1_switch;
    logic w_b2_switch;
    logic w_b3_switch;

    logic r_b0_switch;
    logic r_b1_switch;
    logic r_b2_switch;
    logic r_b3_switch;

    logic[15:0] read_0;
    logic[15:0] read_1;
    logic[15:0] read_2;
    logic[15:0] read_3;

    logic[1:0] w_addr_high;
    logic[7:0] w_addr_low;
    logic[1:0] r_addr_high;
    logic[7:0] r_addr_low;

    logic reg_r_b0_switch;
    logic reg_r_b1_switch;
    logic reg_r_b2_switch;
    //logic reg_r_b3_switch;
    always_comb begin
        w_addr_high = write_address[9:8];
        w_addr_low = write_address[7:0];
        r_addr_high = read_address[9:8];
        r_addr_low = read_address[7:0];

        w_b0_switch = w_addr_high == 2'd0;
        w_b1_switch = w_addr_high == 2'd1;
        w_b2_switch = w_addr_high == 2'd2;
        w_b3_switch = w_addr_high == 2'd3;

        r_b0_switch = r_addr_high == 2'd0;
        r_b1_switch = r_addr_high == 2'd1;
        r_b2_switch = r_addr_high == 2'd2;
        r_b3_switch = r_addr_high == 2'd3;

        read_data = reg_r_b0_switch ? read_0 :
                    reg_r_b1_switch ? read_1 :
                    reg_r_b2_switch ? read_2 :
                    read_3;
    end

    always_ff @(posedge clk) begin
        if(read_enable) begin
            reg_r_b0_switch <= r_b0_switch;
            reg_r_b1_switch <= r_b1_switch;
            reg_r_b2_switch <= r_b2_switch;
            //reg_r_b3_switch <= r_b3_switch;
        end
    end
    
    //
    // Memory Blocks

    SB_RAM40_4K b0(
        .WDATA(write_data),
        .MASK(16'h0000),
        .WADDR(w_addr_low),
        .WE(w_b0_switch && write_enable),
        .WCLKE(1),
        .WCLK(clk),
        .RDATA(read_0),
        .RADDR(r_addr_low),
        .RE(r_b0_switch && read_enable),
        .RCLKE(1),
        .RCLK(clk)
    );

    SB_RAM40_4K b1(
        .WDATA(write_data),
        .MASK(16'h0000),
        .WADDR(w_addr_low),
        .WE(w_b1_switch && write_enable),
        .WCLKE(1),
        .WCLK(clk),
        .RDATA(read_1),
        .RADDR(r_addr_low),
        .RE(r_b1_switch && read_enable),
        .RCLKE(1),
        .RCLK(clk)
    );

    SB_RAM40_4K b2(
        .WDATA(write_data),
        .MASK(16'h0000),
        .WADDR(w_addr_low),
        .WE(w_b2_switch && write_enable),
        .WCLKE(1),
        .WCLK(clk),
        .RDATA(read_2),
        .RADDR(r_addr_low),
        .RE(r_b2_switch && read_enable),
        .RCLKE(1),
        .RCLK(clk)
    );

    SB_RAM40_4K b3(
        .WDATA(write_data),
        .MASK(16'h0000),
        .WADDR(w_addr_low),
        .WE(w_b3_switch && write_enable),
        .WCLKE(1),
        .WCLK(clk),
        .RDATA(read_3),
        .RADDR(r_addr_low),
        .RE(r_b3_switch && read_enable),
        .RCLKE(1),
        .RCLK(clk)
    );
endmodule
