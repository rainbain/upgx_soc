`timescale 1ns/1ps

/* verilator lint_off UNUSEDSIGNAL */

module test_mem_hyper;
    // Dut Signals
    logic clk;
    logic rst_n;

    logic[6:0] data_latency;

    logic      hyperram_cs_n;
    logic      hyperram_ck;
    logic      hyperram_ck_n;
    logic      hyperram_rwds_out;
    logic      hyperram_rwds_oe;
    logic[7:0] hyperram_do;
    logic[7:0] hyperram_di;
    logic      hyperram_d_oen;
    logic      hyperram_rst_n;

    logic       cmd_valid;
    logic       cmd_ready;
    logic       cmd_wren;
    logic       cmd_as;
    logic[31:0] cmd_address;

    logic[15:0]  din;
    logic        din_ready;

    logic[15:0]  dout;
    logic        dout_valid;

    mem_hyper dut(
        .clk(clk),
        .rst_n(rst_n),

        .data_latency(data_latency),

        .hyperram_cs_n(hyperram_cs_n),
        .hyperram_ck(hyperram_ck),
        .hyperram_ck_n(hyperram_ck_n),
        .hyperram_rwds_out(hyperram_rwds_out),
        .hyperram_rwds_oe(hyperram_rwds_oe),
        .hyperram_do(hyperram_do),
        .hyperram_di(hyperram_di),
        .hyperram_d_oen(hyperram_d_oen),
        .hyperram_rst_n(hyperram_rst_n),
        
        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),
        .cmd_wren(cmd_wren),
        .cmd_as(cmd_as),
        .cmd_address(cmd_address),
        
        .din(din),
        .din_ready(din_ready),

        .dout(dout),
        .dout_valid(dout_valid)
    );

    initial clk = 0;
    always #5 clk <= ~clk;   // 100 MHz

    // writes are not center aligned!

    initial begin
        $display("Begin HyperRAM Controller Test");
        
        // Initialize signals
        rst_n = 0;
        clk = 0;

        cmd_valid = 0;
        cmd_wren = 0;
        cmd_as = 0;
        cmd_address = 0;

        data_latency = 12;

        hyperram_di = 0;
        din = 16'h1901;

        // Hold reset for a few cycles
        repeat (3) @(posedge clk);
        rst_n = 1;

        @(posedge clk);

        assert (cmd_ready == 1)
            else $error("Test1 failed, controller not ready.");

        assert (hyperram_cs_n == 1)
            else $error("Test1 failed, chip select active during idle.");

        assert (hyperram_ck == 0)
            else $error("Test1 failed, ck on durning idle");
        
        assert (hyperram_ck_n == 1)
            else $error("Test1 failed, ck_n on durning idle");

        assert (hyperram_rwds_oe == 0)
            else $error("Test1 failed, hyperram_rwds_oe on durning idle");

        // Clock in Command
        cmd_valid = 1;
        cmd_address = 32'hdbaf1aa9;
        cmd_wren = 1;

        @(posedge clk);

        assert (cmd_ready == 0)
            else $error("Test1 failed, controller should not be ready.");
        
        assert (hyperram_cs_n == 0)
            else $error("Test1 failed, chip select should be low");
        
        
        assert (hyperram_rwds_oe == 0)
            else $error("Test1 failed, hyperram_rwds_oe on durning CA");

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen != 1");

        assert (hyperram_do == 8'b00111011)
            else $error("hyperram_do != 0b00111011");
        
        @(negedge clk);

        assert (hyperram_ck == 1)
            else $error("ck != 1");
        
        assert (hyperram_ck_n == 0)
            else $error("ck_n != 0");
        
        @(posedge clk);

        assert (hyperram_do == 8'b01110101)
            else $error("hyperram_do != 0b01110101");
        
        @(negedge clk);

        cmd_valid = 0;

        assert (hyperram_ck == 0)
            else $error("ck != 0");
        
        assert (hyperram_ck_n == 1)
            else $error("ck_n != 1");
        
        @(posedge clk);

        assert (hyperram_do == 8'b11100011)
            else $error("hyperram_do != 0b11100011");
        
        @(posedge clk);

        assert (hyperram_do == 8'b01010101)
            else $error("hyperram_do != 0b01010101");
        
        @(posedge clk);

        assert (hyperram_do == 8'b00000000)
            else $error("hyperram_do != 0b00000000");
        
        @(posedge clk);

        assert (hyperram_do == 8'b00000001)
            else $error("hyperram_do != 0b00000001");

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen != 1");

        assert (hyperram_rwds_oe == 0)
            else $error("hyperram_rwds_oe != 0");

        @(posedge clk);

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen != 1");
        

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen == 1");
        
        assert (hyperram_do == 8'h01)
            else $error("hyperram_do == 0x01");

        assert (hyperram_rwds_oe == 1)
            else $error("hyperram_rwds_oe == 1");

        @(posedge clk);

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen == 1");
        
        assert (hyperram_do == 8'h19)
            else $error("hyperram_do == 0x19");
            
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h2A6F; // 1
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h2A)
            else $error("hyperram_do == 0x2A");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h1E37; // 2
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h1E)
            else $error("hyperram_do == 0x1E");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'hEEEE; // 3
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'hEE)
            else $error("hyperram_do == 0xEE");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h5BA2; // 4
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h5B)
            else $error("hyperram_do == 0x5B");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h0378; // 5
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h03)
            else $error("hyperram_do == 0x03");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h1579; // 6
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h15)
            else $error("hyperram_do == 0x15");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h2468; // 7
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h24)
            else $error("hyperram_do == 0x24");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h09BE; // 8
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h09)
            else $error("hyperram_do == 0x09");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h8F39; // 9
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h8F)
            else $error("hyperram_do == 0x8F");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h3694; // 10
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h36)
            else $error("hyperram_do == 0x36");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'hFE6B; // 11
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'hFE)
            else $error("hyperram_do == 0xFE");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h6969; // 12
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h69)
            else $error("hyperram_do == 0x69");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h1E37; // 13
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h1E)
            else $error("hyperram_do == 0x1E");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h1FFE; // 14
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h1F)
            else $error("hyperram_do == 0x1F");

        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready != 1");

        din = 16'h0506; // 15
        
        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready != 0");

        assert (hyperram_do == 8'h05)
            else $error("hyperram_do == 0x05");
        
        @(posedge clk);

        assert (din_ready == 1)
            else $error("din_ready == 1");

        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready == 0");

        @(posedge clk);

        assert (din_ready == 0)
            else $error("din_ready == 0");

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        $display("Test1 Passed");


        @(posedge clk);

        assert (cmd_ready == 1)
            else $error("Test2 failed, controller not ready.");

        assert (hyperram_cs_n == 1)
            else $error("Test2 failed, chip select active during idle.");

        assert (hyperram_ck == 0)
            else $error("Test2 failed, ck on durning idle");
        
        assert (hyperram_ck_n == 1)
            else $error("Test2 failed, ck_n on durning idle");

        assert (hyperram_rwds_oe == 0)
            else $error("Test2 failed, hyperram_rwds_oe on durning idle");

        // Clock in Command
        cmd_valid = 1;
        cmd_address = 32'hdbaf1aa9;
        cmd_wren = 0;

        @(posedge clk);

        assert (cmd_ready == 0)
            else $error("Test2 failed, controller should not be ready.");
        
        assert (hyperram_cs_n == 0)
            else $error("Test2 failed, chip select should be low");
        
        
        assert (hyperram_rwds_oe == 0)
            else $error("Test2 failed, hyperram_rwds_oe on durning CA");

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen != 1");

        assert (hyperram_do == 8'b10111011)
            else $error("hyperram_do != 0b10111011");
        
        @(negedge clk);

        assert (hyperram_ck == 1)
            else $error("ck != 1");
        
        assert (hyperram_ck_n == 0)
            else $error("ck_n != 0");
        
        @(posedge clk);

        assert (hyperram_do == 8'b01110101)
            else $error("hyperram_do != 0b01110101");
        
        @(negedge clk);

        cmd_valid = 0;

        assert (hyperram_ck == 0)
            else $error("ck != 0");
        
        assert (hyperram_ck_n == 1)
            else $error("ck_n != 1");
        
        @(posedge clk);

        assert (hyperram_do == 8'b11100011)
            else $error("hyperram_do != 0b11100011");
        
        @(posedge clk);

        assert (hyperram_do == 8'b01010101)
            else $error("hyperram_do != 0b01010101");
        
        @(posedge clk);

        assert (hyperram_do == 8'b00000000)
            else $error("hyperram_do != 0b00000000");
        
        @(posedge clk);

        assert (hyperram_do == 8'b00000001)
            else $error("hyperram_do != 0b00000001");

        assert (hyperram_d_oen == 1)
            else $error("hyperram_d_oen != 1");

        assert (hyperram_rwds_oe == 0)
            else $error("hyperram_rwds_oe != 0");

        @(posedge clk);
        
        assert (hyperram_rwds_oe == 0)
            else $error("hyperram_rwds_oe != 0");
        

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(posedge clk);

        @(negedge clk);

        hyperram_di = 8'h69;

        @(posedge clk);
        
        assert (hyperram_rwds_oe == 0)
            else $error("hyperram_rwds_oe == 0");

        @(negedge clk);

        hyperram_di = 8'h32;

        @(posedge clk);
        
        @(negedge clk);
        hyperram_di = 8'h3E;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h3269)
            else $error("dout != 0x3269");

        @(negedge clk);
        hyperram_di = 8'h7F;




        @(negedge clk);
        hyperram_di = 8'h80;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h7F3E)
            else $error("dout != 0x7F3E");

        @(negedge clk);
        hyperram_di = 8'h90;


        
        @(negedge clk);
        hyperram_di = 8'h00;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h9080)
            else $error("dout != 0x9080");

        @(negedge clk);
        hyperram_di = 8'hDA;


        @(negedge clk);
        hyperram_di = 8'hEF;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'hDA00)
            else $error("dout != 0xDA00");

        @(negedge clk);
        hyperram_di = 8'hBE;


        @(negedge clk);
        hyperram_di = 8'hFE;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'hBEEF)
            else $error("dout != 0xBEEF");

        @(negedge clk);
        hyperram_di = 8'hCA;

        
        @(negedge clk);
        hyperram_di = 8'h02;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'hCAFE)
            else $error("dout != 0xCAFE");

        @(negedge clk);
        hyperram_di = 8'h01;


        @(negedge clk);
        hyperram_di = 8'h88;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h0102)
            else $error("dout != 0x0102");

        @(negedge clk);
        hyperram_di = 8'h80;


        @(negedge clk);
        hyperram_di = 8'hFF;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h8088)
            else $error("dout != 0x8088");

        @(negedge clk);
        hyperram_di = 8'h9F;



        @(negedge clk);
        hyperram_di = 8'hCD;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h9FFF)
            else $error("dout != 0x9FFF");

        @(negedge clk);
        hyperram_di = 8'hAB;



        @(negedge clk);
        hyperram_di = 8'h02;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'hABCD)
            else $error("dout != 0xABCD");

        @(negedge clk);
        hyperram_di = 8'h65;



        @(negedge clk);
        hyperram_di = 8'h86;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h6502)
            else $error("dout != 0x6502");

        @(negedge clk);
        hyperram_di = 8'h80;



        @(negedge clk);
        hyperram_di = 8'h0B;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h8086)
            else $error("dout != 0x8086");

        @(negedge clk);
        hyperram_di = 8'hB0;



        @(negedge clk);
        hyperram_di = 8'hEF;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'hB00B)
            else $error("dout != 0xB00B");

        @(negedge clk);
        hyperram_di = 8'h8F;



        @(negedge clk);
        hyperram_di = 8'h90;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h8FEF)
            else $error("dout != 0x8FEF");

        @(negedge clk);
        hyperram_di = 8'h09;



        @(negedge clk);
        hyperram_di = 8'h56;

        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h0990)
            else $error("dout != 0x0990");

        @(negedge clk);
        hyperram_di = 8'h55;


        @(posedge clk);
        @(posedge clk);
        assert (dout_valid == 1)
            else $error("dout_valid != 1");

        assert (dout == 16'h5556)
            else $error("dout != 0x5556");


        @(posedge clk);
        assert (dout_valid == 0)
            else $error("dout_valid == 0");
        
        @(posedge clk);
        assert (dout_valid == 0)
            else $error("dout_valid == 0");

        @(posedge clk);
        assert (dout_valid == 0)
            else $error("dout_valid == 0");

        @(posedge clk);
        assert (dout_valid == 0)
            else $error("dout_valid == 0");




        @(posedge clk);

        $display("Test2 Passed");

        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, test_adder_tb);
    end
endmodule
