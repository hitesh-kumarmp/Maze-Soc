`timescale 1ns / 1ps

module tb_cpu_top;

    reg clk;
    reg rst;

    wire halted;
    wire [31:0] fault_pc;

    wire        retire_valid;
    wire [31:0] retire_pc;
    wire        retire_we;
    wire [4:0]  retire_rd;
    wire [31:0] retire_data;

    wire [31:0] cycle_count;
    wire [31:0] instr_count;
    wire [31:0] stall_count;
    wire [31:0] redirect_count;
    wire [31:0] forward_count;

    integer retired;

    cpu_top #(
        .INIT_FILE("firmware.hex")
    ) dut (
        .clk(clk),
        .rst(rst),

        .halted(halted),
        .fault_pc(fault_pc),

        .retire_valid(retire_valid),
        .retire_pc(retire_pc),
        .retire_we(retire_we),
        .retire_rd(retire_rd),
        .retire_data(retire_data),

        .cycle_count(cycle_count),
        .instr_count(instr_count),
        .stall_count(stall_count),
        .redirect_count(redirect_count),
        .forward_count(forward_count)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        rst = 1;
        retired = 0;

        repeat (5) @(negedge clk);

        rst = 0;
    end

    task check_write;
        input [31:0] expected_pc;
        input [4:0]  expected_rd;
        input [31:0] expected_data;

        begin
            if ((retire_pc   !== expected_pc) ||
                (retire_we   !== 1'b1) ||
                (retire_rd   !== expected_rd) ||
                (retire_data !== expected_data)) begin

                $display("FAIL: PC=%h RD=%d DATA=%h",
                         retire_pc, retire_rd, retire_data);

                $display("Expected: PC=%h RD=%d DATA=%h",
                         expected_pc, expected_rd, expected_data);

                $finish;
            end

            else
                $display("PASS: PC=%h x%0d=%h",
                         retire_pc, retire_rd, retire_data);
        end
    endtask

    task check_no_write;
        input [31:0] expected_pc;

        begin
            if ((retire_pc !== expected_pc) ||
                (retire_we !== 1'b0)) begin

                $display("FAIL: Unexpected retirement at PC=%h",
                         retire_pc);

                $finish;
            end
        end
    endtask

    always @(posedge clk) begin

        if (!rst) begin

            if (halted) begin
                $display("FAIL: CPU fault at PC=%h", fault_pc);
                $finish;
            end

            if (retire_valid) begin

                case (retired)

                    0: check_write(32'h00, 5'd1, 32'd5);

                    1: check_write(32'h04, 5'd2, 32'd12);

                    2: check_write(32'h08, 5'd3, 32'h10000000);

                    3: check_no_write(32'h0C);

                    4: check_write(32'h10, 5'd4, 32'd12);

                    5: check_write(32'h14, 5'd5, 32'd24);

                    default: check_no_write(32'h18);

                endcase

                retired = retired + 1;

                if (retired == 9) begin

                    if (stall_count !== 32'd1) begin
                        $display("FAIL: Incorrect load-use stall count");
                        $finish;
                    end

                    if (forward_count < 3) begin
                        $display("FAIL: Forwarding check");
                        $finish;
                    end

                    if (redirect_count < 2) begin
                        $display("FAIL: Jump redirect check");
                        $finish;
                    end

                    $display("============================");
                    $display("CPU SMOKE TEST PASSED");
                    $display("============================");
                    $display("Cycles     : %0d", cycle_count + 1);
                    $display("Retired    : %0d", instr_count + 1);
                    $display("Stalls     : %0d", stall_count);
                    $display("Redirects  : %0d", redirect_count);
                    $display("Forwarding : %0d", forward_count);
                    $display("============================");

                    $finish;
                end
            end
        end
    end

    initial begin
        #10000;
        $display("FAIL: Simulation timeout");
        $finish;
    end

endmodule