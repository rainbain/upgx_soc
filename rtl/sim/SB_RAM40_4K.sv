module SB_RAM40_4K(
    input  logic[15:0] WDATA, // Write Data input
    input  logic[15:0] MASK,  // Masks write operations for individual data bit-lines.
    input  logic[7:0]  WADDR, // Write Address input. Selects one of 256 possible RAM locations.
    input  logic       WE,    // Write Enable input.
    input  logic       WCLKE, // Write Clock Enable input
    input  logic       WCLK,  // Write Clock input. ising Edge.
    output logic[15:0] RDATA, // Read Data output.
    input  logic[7:0]  RADDR, // Read Address input. Selects one of 256 possible RAM locations.
    input  logic       RE,    // Read Enable input. Only available for SB_RAM256x16 configurations.
    input  logic       RCLKE, // Read Clock Enable input.
    input  logic       RCLK   // Read Clock input. Rising Edge.
);
    logic[15:0] mem[0:255];

    // Write port - rising edge WCLK, gated by WCLKE and WE
    // MASK is active-high: a 1 bit PREVENTS the write to that bit-line
    always_ff @(posedge WCLK) begin
        if(WCLKE && WE) begin
            for(int i = 0; i < 16; i++) begin
                if(!MASK[i]) begin
                    mem[WADDR][i] <= WDATA[i];
                end
            end
        end
    end

    // Read port - rising edge RCLK, gated by RCLKE and RE
    always_ff @(posedge RCLK) begin
        if(RCLKE && RE) begin
            RDATA <= mem[RADDR];
        end
    end

    // Initialise memory to zero so simulation starts clean
    initial begin
        for(int i = 0; i < 256; i++) begin
            mem[i] = '0;
        end
        RDATA = '0;
    end
endmodule
