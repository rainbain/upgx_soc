/*
 * SB_SPRAM256KA simulation block (toy model)
 * Functional model for SoC emulation only.
 * Unsupported signals: STANDBY, SLEEP, POWEROFF
 * Not timing-accurate.
 */

 `timescale 1ns/1ps

module SB_SPRAM256KA(
    input  wire[13:0]   ADDRESS,
    input  wire[3:0]   MASKWREN,
    input  wire            WREN,
    input  wire              CS,
    input  wire              CK,
    input  wire[15:0]        DI,
    output reg[15:0]         DO,
    input  wire          STANDBY,
    input  wire            SLEEP,
    input  wire         POWEROFF
);

    reg[15:0] memory[0:16383];

    always @ (posedge CK) begin
        if(CS) begin
            if(WREN) begin
                if(MASKWREN[3]) memory[ADDRESS][15:12] <= DI[15:12];
                if(MASKWREN[2]) memory[ADDRESS][11:8] <= DI[11:8];
                if(MASKWREN[1]) memory[ADDRESS][7:4] <= DI[7:4];
                if(MASKWREN[0]) memory[ADDRESS][3:0] <= DI[3:0];
            end else begin
                DO <= memory[ADDRESS];
            end
        end
    end
endmodule