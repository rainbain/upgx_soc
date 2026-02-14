module top_level (
    output reg led
);

    // Internal 12 MHz oscillator
    wire clk;

    SB_HFOSC #(
        .CLKHF_DIV("0b10")  // 12 MHz
    ) hfosc_inst (
        .CLKHFPU(1'b1),  // power up
        .CLKHFEN(1'b1),  // enable
        .CLKHF(clk)
    );

    // Counter for 10 Hz blink
    reg [23:0] counter = 0;  // enough bits for 600,000

    always @(posedge clk) begin
        if (counter == 24'd12000000) begin
            counter <= 0;
            led <= ~led;
        end else begin
            counter <= counter + 1;
        end
    end

endmodule
