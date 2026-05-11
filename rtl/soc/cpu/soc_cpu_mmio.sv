// This module implements the MMIO of the main CPU
// Its mapped in by the SoC
// Register Map
// ------------
//   Full Address   perf_address[7:0]   Register
//   0x80000200     0x00                ICache invalidate  — write only, [14:5] = index
//   0x80000202     0x01                ICache flush       — write only, [14:5] = index
//   0x80000204     0x02                DCache invalidate  — write only, [14:5] = index
//   0x80000206     0x03                DCache flush       — write only, [14:5] = index
//   0x80000208     0x05                HyperRAM config    — read/write
//                                        [6:0] = data_latency: DDR clock edges until data.
//                                                Note: effective latency in SDR cycles = [6:0] / 2.
//                                        [7]   = as: HyperRAM address space select line,
//                                                forwarded directly to the HyperRAM controller.
//   0x8000020C     0x04                Reserved
//

module soc_cpu_mmio(
    input wire         clk,
    input wire         rst_n,

    input  logic       perf_valid,
    output logic       perf_ready,
    input  logic[7:0]  perf_address,
    input  logic       perf_wren,
    input  logic[15:0] perf_write_data,

    output logic       perf_rsp_valid,
    output logic[15:0] perf_rsp_data,


    output logic       i_mnt_valid,
    input  logic       i_mnt_ready,
    output logic       i_mnt_flush,
    output logic[9:0]  i_mnt_index,

    output logic       d_mnt_valid,
    input  logic       d_mnt_ready,
    output logic       d_mnt_flush,
    output logic[9:0]  d_mnt_index,

    
    output logic[6:0]  mem_data_latency,
    output logic       mem_as
);
    localparam ICACHE_BASE = 7'h00;
    localparam DCACHE_BASE = 7'h01;
    localparam MEMCFG_BASE = 7'h02;

    always_ff @(posedge clk) begin
        perf_rsp_valid <= 1'b0;

        if(perf_valid && perf_ready) begin
            case(perf_address[7:1])
                ICACHE_BASE: begin
                    if(perf_wren) begin
                        perf_ready <= 1'b0;
                        i_mnt_valid <= 1'b1;
                        i_mnt_flush <= perf_address[0];
                        i_mnt_index <= perf_write_data[14:5];
                    end
                end

                DCACHE_BASE: begin
                    if(perf_wren) begin
                        perf_ready <= 1'b0;
                        d_mnt_valid <= 1'b1;
                        d_mnt_flush <= perf_address[0];
                        d_mnt_index <= perf_write_data[14:5];
                    end
                end

                MEMCFG_BASE: begin
                    if(perf_address[0] == 0) begin
                        if(perf_wren) begin
                            mem_data_latency <= perf_write_data[6:0];
                            mem_as <= perf_write_data[7];
                        end else begin
                            perf_rsp_data <= {8'h0, mem_as, mem_data_latency};
                        end
                    end
                end

                default: begin
                end
            endcase

            if(!perf_wren) begin
                perf_rsp_valid <= 1'b1;
            end
        end

        if(d_mnt_valid && d_mnt_ready) begin
            perf_ready <= 1'b1;
            d_mnt_valid <= 1'b0;
        end

        if(i_mnt_valid && i_mnt_ready) begin
            perf_ready <= 1'b1;
            i_mnt_valid <= 1'b0;
        end

        if(~rst_n) begin
            i_mnt_valid <= 1'b0;
            d_mnt_valid <= 1'b0;
            perf_ready <= 1'b1;
        end
    end

    // Accept unused
    logic _unused_ok;
    assign _unused_ok = &{perf_write_data[15]};
endmodule
