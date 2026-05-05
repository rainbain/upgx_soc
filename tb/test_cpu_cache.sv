`timescale 1ns/1ps




module test_cpu_cache;
    initial begin
        static int seed = 32'hDEADBEEF;
        void'($urandom(seed));
    end
    
    // DUT counters
    int mem_read_count;
    int mem_write_count;

    // DUT Signals
    logic clk;
    logic rst_n;

    logic       cmd_valid;
    logic       cmd_ready;
    logic       cmd_wren;
    logic[28:0] cmd_address;
    logic[31:0] cmd_data;
    logic[3:0]  cmd_mask;

    logic       rsp_valid;
    logic[31:0] rsp_data;

    logic       mem_cmd_valid;
    logic       mem_cmd_ready;
    logic       mem_cmd_wren;
    logic[25:0] mem_cmd_addr;

    logic[15:0] mem_din;
    logic       mem_din_ready;

    logic[15:0] mem_dout;
    logic       mem_dout_valid;

    soc_cpu_cache cpu_cache(
        .clk(clk),
        .rst_n(rst_n),

        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),
        .cmd_wren(cmd_wren),
        .cmd_address(cmd_address),
        .cmd_data(cmd_data),
        .cmd_mask(cmd_mask),

        .rsp_valid(rsp_valid),
        .rsp_data(rsp_data),

        .mem_cmd_valid(mem_cmd_valid),
        .mem_cmd_ready(mem_cmd_ready),
        .mem_cmd_wren(mem_cmd_wren),
        .mem_cmd_addr(mem_cmd_addr),

        .mem_din(mem_din),
        .mem_din_ready(mem_din_ready),

        .mem_dout(mem_dout),
        .mem_dout_valid(mem_dout_valid)
    );


    //
    // External Memory Simulator
    //

    // 2 MB memory of random values
    logic[15:0] mem [0:1048575];

    initial begin
        for (int i = 0; i < 1048576; i++) begin
            mem[i] = $urandom_range(0, 65535)[15:0];
        end
    end

    // Simulate memory controller
    logic[3:0] memory_burst_counter;
    logic memory_active;
    logic[25:0] memory_address;
    logic memory_wren;

    logic[19:0] burst_mem_addr;

    always_comb begin
        burst_mem_addr = {memory_address, memory_burst_counter}[19:0];

        if (!memory_active) begin
            mem_cmd_ready = ($urandom_range(0,99) >= 30); // Random stall 30% of the time
        end else begin
            mem_cmd_ready = 0;
        end
    end

    always @ (posedge clk) begin
        // Accept a transfer
        if(mem_cmd_ready && mem_cmd_valid) begin
            memory_active <= 1;
            memory_burst_counter <= 0;
            memory_address <= mem_cmd_addr;
            memory_wren <= mem_cmd_wren;
        end

        // Transfer Data
        mem_din_ready <= 0;
        mem_dout_valid <= 0;
        if(memory_active) begin
            if(memory_wren) begin
                if ($urandom_range(0,99) >= 30) begin // Random Stall Write 30%
                    // Write
                    mem_din_ready <= 1;
                end else begin
                    mem_din_ready <= 0;
                end

                if(mem_din_ready) begin
                    mem[burst_mem_addr] <= mem_din;
                    mem_write_count <= mem_write_count + 1;
                end


                if(memory_burst_counter == 15 && mem_din_ready) begin
                    memory_active <= 0;
                end

                if(mem_din_ready) begin
                    memory_burst_counter <= memory_burst_counter + 1;
                end
            end else begin
                if ($urandom_range(0,99) >= 30) begin // Random Stall Read 30%
                    mem_dout <= mem[burst_mem_addr];
                    mem_dout_valid <= 1;

                    memory_burst_counter <= memory_burst_counter + 1;

                    if(memory_burst_counter == 15)
                        memory_active <= 0;
                    end
                else begin
                    mem_dout_valid <= 0;
                end
            end
        end

        if(!rst_n) begin
            memory_active <= 0;
        end
    end

    // Counters
    always @ (posedge clk) begin
        if(mem_dout_valid) begin
            mem_read_count <= mem_read_count + 1;
        end

        if(mem_din_ready) begin
            //mem_write_count <= mem_write_count + 1;
        end
    end

    //
    // Testbench
    //

    // Clock generation: 100 MHz (10 ns period)
    initial clk = 0;
    always #5 clk <= ~clk;   // 100 MHz

    logic[15:0] mem_local [0:1048575];

    // Test sequence
    initial begin
        int v;

        // Reset
        cmd_valid = 0;
        cmd_wren = 0;
        cmd_address = 0;
        cmd_data = 0;
        cmd_mask = 0;

        rst_n = 0;

        // Hold reset for a few cycles
        repeat (3) @(posedge clk);
        rst_n = 1;

        // Idle few cycles
        repeat (3) @(posedge clk);


        $display("TEST 1, Fill and use first cache line");

        // Read from 0x315 (word addressed)
        cmd_address = 29'h00000315;
        cmd_wren = 0;
        cmd_valid = 1;

        v = {mem[1706], mem[1707]};

        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Read another value from the same line
        cmd_address = 29'h00000313;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Read a value for a nabbing line
        cmd_address = 29'h0000031E;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Read a value from the first line we used, but 1 tag over (require refill but not flush)
        cmd_address = 29'h0355;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Assert counters
        assert(mem_read_count == 48)
            else $error("mem_read_count == 48");
        assert(mem_write_count == 0)
            else $error("mem_write_count == 0");
        
        mem_read_count = 0;
        mem_write_count = 0;
        
        // Write to the value we just read, but only the 1st and 3rd bytes
        cmd_address = 29'h0355;
        cmd_wren = 1;
        cmd_data = 32'hDE00AD00;
        cmd_mask = 4'b1010;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Read from the value next to it
        cmd_address = 29'h0356;
        cmd_wren = 0;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Our value should not of been flushed to RAM just yet
        assert({{mem[1706], mem[1707]}} == v)
            else $error("{mem[1706], mem[1707]} == %x", v); 

        // Read the first value we ever read
        cmd_address = 29'h00000315;
        while (!cmd_ready) @(posedge clk);
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        // Our value should of been flushed to RAM now
        assert({{mem[1706], mem[1707]}} == {8'hDE, v[23:16], 8'hAD, v[7:0]})
            else $error("{mem[1706], mem[1707]} == %x", {8'hDE, v[23:16], 8'hAD, v[7:0]}); 

        cmd_valid = 0;

        // Assert counters
        assert(mem_read_count == 16)
            else $error("mem_read_count == 16");
        assert(mem_write_count == 16)
            else $error("mem_write_count == 16");

        repeat (16) @(posedge clk);

        //
        // END OF DIRECTED TEST
        //

        //
        // START OF STRESS TEST
        //
        cmd_valid = 1;
        // Make local copy to compare to
        for(int i = 0; i < 1048576; i++) begin
            mem_local[i] = mem[i];
        end

        for (int i = 0; i < 1000000; i++) begin
            logic [28:0] address;
            logic [19:0] local_mem_addr1;
            logic [19:0] local_mem_addr2;

            // Random idle gap before issuing command
            while ($urandom_range(0,99) < 30) begin // Random Stall Valid
                cmd_valid = 0;
                // We can fill it with random data in our down time surre
                address = $urandom_range(0, 65535)[28:0];
                cmd_address = address;

                cmd_wren = $urandom_range(0,1)[0];
                @(posedge clk);
            end
            cmd_valid = 1;

            address = $urandom_range(0, 65535)[28:0];
            cmd_address = address;

            cmd_wren = $urandom_range(0,1)[0];

            local_mem_addr1 = 20'(address << 29'h1);
            local_mem_addr2 = 20'((address << 29'h1) + 29'h1);

            if(!cmd_wren) begin
                // Queue expected read value
                expected_rsp_q.push_back({mem_local[local_mem_addr1], mem_local[local_mem_addr2]});
            end else begin
                // Carry out write
                cmd_mask = $urandom_range(0, 15)[3:0];
                cmd_data = $urandom_range(0, 4294967295);

                if(cmd_mask[3])mem_local[local_mem_addr1][15:8] = cmd_data[31:24];
                if(cmd_mask[2])mem_local[local_mem_addr1][7:0] = cmd_data[23:16];
                if(cmd_mask[1])mem_local[local_mem_addr2][15:8] = cmd_data[15:8];
                if(cmd_mask[0])mem_local[local_mem_addr2][7:0] = cmd_data[7:0];
            end

            // Transaction
            while (!cmd_ready) @(posedge clk) begin
                // More garbo
                address = $urandom_range(0, 65535)[28:0];
                cmd_address = address;

                cmd_wren = $urandom_range(0,1)[0];
            end
            @(posedge clk);
            while (!cmd_ready) @(posedge clk) begin
                // Garbo 2
                address = $urandom_range(0, 65535)[28:0];
                cmd_address = address;

                cmd_wren = $urandom_range(0,1)[0];
            end
        end



        // ? rsp_valid, rsp_data
        $finish;

    end

    //
    // Check Responses
    //

    logic [31:0] expected_rsp_q[$];
    initial begin
        expected_rsp_q.push_back({mem[1578], mem[1579]});
        expected_rsp_q.push_back({mem[1574], mem[1575]});
        expected_rsp_q.push_back({mem[1596], mem[1597]});
        expected_rsp_q.push_back({mem[1706], mem[1707]});
        expected_rsp_q.push_back({mem[1708], mem[1709]});
        expected_rsp_q.push_back({mem[1578], mem[1579]});
    end

    always @(posedge clk) begin
        if (rsp_valid) begin
            if (expected_rsp_q.size() == 0) begin
                $error("Received unexpected response: %h", rsp_data);
            end
            else begin
                logic [31:0] expected;
                expected = expected_rsp_q.pop_front();

                if (rsp_data !== expected) begin
                    $error("Memory Read Mismatch! Expected %h, Got %h", expected, rsp_data);
                end
                else begin
                    $display("Memory Read Match: %h", rsp_data);
                end
            end
        end
    end

    // Waveform dump
    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, test_cpu_cache);
    end
endmodule
