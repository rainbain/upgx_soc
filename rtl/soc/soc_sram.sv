/*
 * soc_sram - 32-bit SRAM wrapper using Lattice SB_SPRAM256KA blocks
 * - Single-cycle read/write
 * - Uses two 16-bit SPRAM blocks
 * - Supports 32-bit word with per-byte write mask
 * - Functional model for SoC emulation, not timing-accurate
 */

 `timescale 1ns/1ps

module soc_sram(
    input  wire              clk, // Clock
    input  wire[15:0]    address, // Address
    input  wire[3:0]  write_mask, // Write Mask per Byte
    input  wire             wren, // Write Enable
    input  wire               cs, // Chip Select
    output reg             ready, // Output Ready

    input  wire[31:0]    data_in,
    output wire[31:0]   data_out
);
    // Asigned address
    wire[13:0] mem_addr = address[15:2];

    // Use Lattice SPRAM Blocks
    SB_SPRAM256KA ramfn_inst1(
        .ADDRESS(mem_addr),
        .MASKWREN({write_mask[3], write_mask[3], write_mask[2], write_mask[2]}),
        .WREN(wren),
        .CHIPSELECT(cs),
        .CLOCK(clk),
        .DATAIN(data_in[31:16]),
        .DATAOUT(data_out[31:16]),
        .STANDBY(1'b0),
        .SLEEP(1'b0),
        .POWEROFF(1'b1)
    );

    SB_SPRAM256KA ramfn_inst2(
        .ADDRESS(mem_addr),
        .MASKWREN({write_mask[1], write_mask[1], write_mask[0], write_mask[0]}),
        .WREN(wren),
        .CHIPSELECT(cs),
        .CLOCK(clk),
        .DATAIN(data_in[15:0]),
        .DATAOUT(data_out[15:0]),
        .STANDBY(1'b0),
        .SLEEP(1'b0),
        .POWEROFF(1'b1)
    );

    always @ (posedge clk) begin
        ready <= cs;
    end

endmodule