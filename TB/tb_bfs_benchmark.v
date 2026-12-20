`timescale 1ns / 1ps

module tb_bfs_benchmark;

    reg clk = 0;
    reg rst = 1;

    reg en = 0;
    reg [3:0] we = 0;
    reg [7:0] addr = 0;
    reg [31:0] wdata = 0;

    wire [31:0] rdata;

    reg [31:0] walls [0:31];

    integer row, col;
    integer timeout;
    integer cycles;
    integer distance;
    integer reachable;

    always #5 clk = ~clk;

    bfs_engine dut (
        .clk(clk),
        .rst(rst),
        .en(en),
        .we(we),
        .addr(addr),
        .wdata(wdata),
        .rdata(rdata)
    );

    task write_reg;
        input [7:0] a;
        input [31:0] d;
        begin
            @(negedge clk);
            en = 1;
            we = 4'b1111;
            addr = a;
            wdata = d;

            @(negedge clk);
            en = 0;
            we = 0;
        end
    endtask

    task benchmark;
        input [7:0] test_id;
        begin

            for (row = 0; row < 32; row = row + 1)
                write_reg(128 + row*4, walls[row]);

            // Start (1,1), goal (29,29)
            write_reg(8'h04, 33);
            write_reg(8'h08, 957);

            // Launch BFS
            write_reg(8'h00, 1);

            addr = 8'h0C;

            #1;

            timeout = 0;

            while (rdata[1] !== 1'b1 &&
                   timeout < 4096) begin
                @(negedge clk);
                #1;
                timeout = timeout + 1;
            end

            if (timeout == 4096) begin
                $display("TEST %0d: TIMEOUT", test_id);
            end
            else begin

                reachable = rdata[2];

                addr = 8'h10;
                #1;
                distance = rdata;

                addr = 8'h18;
                #1;
                cycles = rdata;

                $display("--------------------------");
                $display("TEST       : %0d", test_id);
                $display("Reachable  : %0d", reachable);
                $display("Distance   : %0d", distance);
                $display("BFS cycles : %0d", cycles);
                $display("Latency ns : %0d", cycles * 10);
                $display("--------------------------");

            end
        end
    endtask

    initial begin

        repeat (5) @(negedge clk);
        rst = 0;

        // TEST 1: Open interior

        for (row = 0; row < 32; row = row + 1)
            walls[row] = 32'hFFFFFFFF;

        for (row = 1; row <= 29; row = row + 1)
            for (col = 1; col <= 29; col = col + 1)
                walls[row][col] = 0;

        benchmark(1);

        // TEST 2: Serpentine corridor

        for (row = 0; row < 32; row = row + 1)
            walls[row] = 32'hFFFFFFFF;

        for (row = 1; row <= 29; row = row + 2) begin

            for (col = 1; col <= 29; col = col + 1)
                walls[row][col] = 0;

            if (row < 29) begin
                if (((row - 1) / 2) % 2 == 0)
                    walls[row + 1][29] = 0;
                else
                    walls[row + 1][1] = 0;
            end

        end

        benchmark(2);

        // TEST 3: Unreachable goal

        for (row = 0; row < 32; row = row + 1)
            walls[row] = 32'hFFFFFFFF;

        for (row = 1; row <= 29; row = row + 1)
            for (col = 1; col <= 29; col = col + 1)
                walls[row][col] = 0;

        walls[15] = 32'hFFFFFFFF;

        benchmark(3);

        $finish;

    end

endmodule