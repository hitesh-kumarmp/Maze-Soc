`timescale 1ns / 1ps

module tb_tile_ram;

    reg clk;
    reg cpu_en;
    reg cpu_we;

    reg [9:0] cpu_addr;
    reg [7:0] cpu_wdata;

    wire [7:0] cpu_rdata;

    reg vga_en;
    reg [9:0] vga_addr;

    wire [7:0] vga_rdata;

    tile_ram dut (
        .clk(clk),
        .cpu_en(cpu_en),
        .cpu_we(cpu_we),
        .cpu_addr(cpu_addr),
        .cpu_wdata(cpu_wdata),
        .cpu_rdata(cpu_rdata),
        .vga_en(vga_en),
        .vga_addr(vga_addr),
        .vga_rdata(vga_rdata)
    );

    always #5 clk = ~clk;

    integer i;

    initial begin

        clk       = 0;
        cpu_en    = 0;
        cpu_we    = 0;
        cpu_addr  = 0;
        cpu_wdata = 0;

        vga_en   = 0;
        vga_addr = 0;

        // Write all 1024 tiles

        for (i = 0; i < 1024; i = i + 1) begin

            @(negedge clk);

            cpu_en    = 1;
            cpu_we    = 1;
            cpu_addr  = i;
            cpu_wdata = i % 5;

        end

        // Simultaneous CPU and VGA reads

        @(negedge clk);

        cpu_we = 0;
        vga_en = 1;

        for (i = 0; i < 1024; i = i + 1) begin

            cpu_addr = i;
            vga_addr = 1023 - i;

            @(posedge clk);
            #1;

            if (cpu_rdata !== (i % 5)) begin
                $display("FAIL: CPU port at %d", i);
                $finish;
            end

            if (vga_rdata !== ((1023-i) % 5)) begin
                $display("FAIL: VGA port at %d", 1023-i);
                $finish;
            end

            @(negedge clk);

        end

        $display("ALL TILE RAM TESTS PASSED");

        $finish;

    end

endmodule