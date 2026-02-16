/*
 * SB_SPI simulation block (toy model)
 *
 * This module is a simplified SPI for SoC integration testing only.
 * - Master mode only
 * - Hard-coded clocks
 * - No IRQ handling
 * - No trailing/lead delays
 * - Used only for high-level SoC emulation on iCE40UP5K
 *
 * This is NOT timing-accurate and does not replace the real SPI IP.
 */

 `timescale 1ns/1ps

module SB_SPI(
    input wire SBCLKI,
    input wire SBRWI,
    input wire SBSTBI,
    input wire SBADRI0,
    input wire SBADRI1,
    input wire SBADRI2,
    input wire SBADRI3,
    input wire SBADRI4,
    input wire SBADRI5,
    input wire SBADRI6,
    input wire SBADRI7,
    input wire SBDATI0,
    input wire SBDATI1,
    input wire SBDATI2,
    input wire SBDATI3,
    input wire SBDATI4,
    input wire SBDATI5,
    input wire SBDATI6,
    input wire SBDATI7,
    output wire SBDATO0,
    output wire SBDATO1,
    output wire SBDATO2,
    output wire SBDATO3,
    output wire SBDATO4,
    output wire SBDATO5,
    output wire SBDATO6,
    output wire SBDATO7,
    output reg SBACKO,
    output wire SPIIRQ,
    output wire SPIWKUP,
    input wire MI,
    output reg SO,
    output wire SOE,
    input wire SI,
    output reg MO,
    output wire MOE,
    input wire SCKI,
    output wire SCKO,
    input wire SCSNI,
    output wire MCSNO0,
    output wire MCSNO1,
    output wire MCSNO2,
    output wire MCSNO3,
    output wire MCSNOE0,
    output wire MCSNOE1,
    output wire MCSNOE2,
    output wire MCSNOE3
);
    // Unused signals
    assign SPIIRQ = 1'b0;
    assign SPIWKUP = 1'b0;
    assign SOE = 1'b0;
    assign MO = 1'b0;
    assign MOE = 1'b1;
    assign SCKO = 1'b0;
    assign MCSNOE0 = 1'b1;
    assign MCSNOE1 = 1'b1;
    assign MCSNOE2 = 1'b1;
    assign MCSNOE3 = 1'b1;

    wire[7:0] address = {SBADRI7, SBADRI6, SBADRI5, SBADRI4,
                         SBADRI3, SBADRI2, SBADRI1, SBADRI0};
    
    wire[7:0] data_in = {SBDATI7, SBDATI6, SBDATI5, SBDATI4,
                         SBDATI3, SBDATI2, SBDATI1, SBDATI0};
    
    reg[7:0] data_out;
    assign SBDATO0 = data_out[0];
    assign SBDATO1 = data_out[1];
    assign SBDATO2 = data_out[2];
    assign SBDATO3 = data_out[3];
    assign SBDATO4 = data_out[4];
    assign SBDATO5 = data_out[5];
    assign SBDATO6 = data_out[6];
    assign SBDATO7 = data_out[7];
    assign MCSNO0 = 0;
    assign MCSNO1 = 0;
    assign MCSNO2 = 0;
    assign MCSNO3 = 0;


    // Register Mapping
    typedef struct packed {
        logic [1:0] TIdle_XCNT;   // Idle delay before CS assertion (0.5–2 SCK periods)
        logic [2:0] TTrail_XCNT;  // Delay from last SCK edge to CS deassertion (0.5–4 periods)
        logic [2:0] TLead_XCNT;   // Delay from CS assertion to first SCK edge (0.5–max periods)
    } spicr0_t;

    typedef struct packed {
        logic       SPE;           // SPI enable: 0=disabled (idle), 1=enabled and pins active
        logic       WKUPEN_USER;   // Wake-up enable via user chip select (spi_scsn low)
        logic       reserved5;     // Reserved
        logic       TXEDGE;        // TX edge select: 0=opposite of RX edge, 1=same edge as RX
        logic [3:0] reserved3_0;   // Reserved
    } spicr1_t;

    typedef struct packed {
        logic MSTR;        // Master/slave select: 0=slave mode, 1=master mode
        logic MCSH;        // Master CS hold: keep CS low when idle between transfers
        logic SDBRE;       // Slave dummy-byte response enable (Lattice extension)
        logic reserved4;   // Reserved
        logic CPOL;        // Clock polarity: 0=SCK idle low, 1=SCK idle high
        logic CPHA;        // Clock phase: 0=capture on first edge, 1=capture on second edge
        logic LSBF;        // Bit order: 0=MSB first, 1=LSB first
        logic reserved0;   // Reserved
    } spicr2_t;

    typedef struct packed {
        logic [1:0] reserved7_6;  // Reserved
        logic [5:0] DIVIDER;      // Clock divider: SCK = sys_clk / (DIVIDER + 1), must be >= 1
    } spibr_t;

    typedef struct packed {
        logic [3:0] reserved7_4;  // Reserved
        logic       CSN_3;        // Master CS line 3 (active low)
        logic       CSN_2;        // Master CS line 2 (active low)
        logic       CSN_1;        // Master CS line 1 (active low)
        logic       CSN_0;        // Master CS line 0 (active low, pre-assigned pin)
    } spicsr_t;

    // SPI Status Register (SPISR)
    typedef struct packed {
        logic TIP;          // Transfer in progress: 0=complete, 1=active transmit/receive
        logic BUSY;         // Busy flag: 0=idle, 1=CS asserted during transfer
        logic reserved5;    // Reserved
        logic TRDY;         // TX ready: transmit data register empty
        logic RRDY;         // RX ready: receive data register contains valid data
        logic reserved2;    // Reserved
        logic ROE;          // Receive overrun error: new data arrived before previous was read
        logic MDF;          // Mode fault: slave CS asserted while in master mode
    } spisr_t;

    typedef struct packed {
        logic [3:0] reserved7_5; // Reserved
        logic       IRQTRDY;     // Interrupt for TX ready (SPISR[TRDY])
        logic       IRQRRDY;     // Interrupt for RX ready (SPISR[RRDY])
        logic       IRQROE;      // Interrupt for receive overrun (SPISR[ROE])
        logic       IRQMDF;      // Interrupt for mode fault (SPISR[MDF])
    } spiirq_t;

    spicr0_t SPICR0;
    spicr1_t SPICR1;
    spicr2_t SPICR2;
    spibr_t SPIBR;
    reg[7:0] SPITXDR;
    reg[7:0] SPIRXDR;
    spicsr_t SPICSR;
    spisr_t SPISR = '{TIP: 1'b0, BUSY: 1'b0, reserved5: 1'b0,
                  TRDY: 1'b1, RRDY: 1'b0, reserved2: 1'b0,
                  ROE: 1'b0, MDF: 1'b0};
    spiirq_t SPIIRQ_reg;
    spiirq_t SPIIRQEN;

    wire[3:0] addr = address[3:0];

    // Bus interface
    always @ (posedge SBCLKI) begin
        if(SBSTBI) begin
            SBACKO <= 1; // Acknolidge Transaction

            if(addr == 4'b1000) begin
                if(SBRWI) SPICR0 <= data_in;
                else data_out <= SPICR0;
            end else if (addr == 4'b1001) begin
                if(SBRWI) SPICR1 <= data_in;
                else data_out <= SPICR1;
            end else if (addr == 4'b1010) begin
                if(SBRWI) SPICR2 <= data_in;
                else data_out <= SPICR2;
            end else if (addr == 4'b1011) begin
                if(SBRWI) SPIBR <= data_in;
                else data_out <= SPIBR;
            end else if (addr == 4'b1101) begin
                if(SPISR.TRDY && SBRWI) begin
                    SPISR.TRDY <= 1'b0;
                    SPITXDR <= data_in;
                end
            end else if (addr == 4'b1110) begin
                // Clear rxready
                if(SPISR.RRDY && !SBRWI) begin
                    SPISR.RRDY <=  1'b0; // RX Not Ready
                    data_out <= SPIRXDR;
                end
            end else if (addr == 4'b1111) begin
                if(SBRWI) SPICSR <= data_in;
                else data_out <= SPICSR;
            end else if (addr == 4'b1100) begin
                if(!SBRWI) data_out <= SPISR;
            end else if (addr == 4'b0110) begin
                if(SBRWI) SPIIRQ_reg <= data_in;
                else data_out <= SPIIRQ_reg;
            end else if (addr == 4'b0111) begin
                if(SBRWI) SPIIRQEN <= data_in;
                else data_out <= SPIIRQEN;
            end
        end else begin
            SBACKO <= 0; // Do not acknolidge transaction.
        end
    end


    reg SCKI_prev;
    reg[2:0] counter_rx;
    reg[2:0] counter_tx;
    reg[7:0] rx_in;

    always @ (posedge SBCLKI) begin
        SCKI_prev <= SCKI;

        // Posedge
        if(!SCKI_prev && SCKI) begin
            if(SCSNI) begin
                // Chip not selected, reset state
                counter_rx <= 0;
            end else begin
                rx_in[0] <= SI;
                rx_in[7:1] <= rx_in[6:0];
                counter_rx <= counter_rx + 1;

                if(counter_rx == 7) begin
                    if(!SPISR.RRDY) begin
                        SPISR.RRDY <= 1;
                        SPIRXDR <= {rx_in[6:0], SI};
                    end
                end
            end
        end

        // Negative Edge
        if(SCKI_prev && !SCKI) begin
            if(SCSNI) begin
                // chip not selected, reset state
                counter_tx <= 0;
            end else begin
                SO <= SPITXDR[7];
                SPITXDR[7:1] <= SPITXDR[6:0];
                counter_tx <= counter_tx + 1;

                if(counter_tx == 7) begin
                    if(!SPISR.TRDY) begin
                        SPISR.TRDY <= 1;
                    end
                end
            end
        end
    end

endmodule