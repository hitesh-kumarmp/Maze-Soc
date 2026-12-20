module cpu_top #(
    parameter INIT_FILE = "firmware.hex"
)(
    input  wire        clk,
    input  wire        rst,

    output wire        halted,
    output wire [31:0] fault_pc,

    output wire        retire_valid,
    output wire [31:0] retire_pc,
    output wire        retire_we,
    output wire [4:0]  retire_rd,
    output wire [31:0] retire_data,

    output wire [31:0] cycle_count,
    output wire [31:0] instr_count,
    output wire [31:0] stall_count,
    output wire [31:0] redirect_count,
    output wire [31:0] forward_count
);

    wire        bus_en;
    wire [3:0]  bus_we;
    wire [31:0] bus_addr;
    wire [31:0] bus_wdata;
    wire [31:0] bus_rdata;

    rv32_core #(
        .INIT_FILE(INIT_FILE),
        .ENABLE_MMIO(0)
    ) u_core (
        .clk(clk),
        .rst(rst),

        .bus_en(bus_en),
        .bus_we(bus_we),
        .bus_addr(bus_addr),
        .bus_wdata(bus_wdata),
        .bus_rdata(bus_rdata),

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

    data_bram #(
        .ADDR_WIDTH(12)
    ) u_dmem (
        .clk(clk),
        .en(bus_en),
        .we(bus_we),
        .addr(bus_addr),
        .wd(bus_wdata),
        .rd(bus_rdata)
    );

endmodule