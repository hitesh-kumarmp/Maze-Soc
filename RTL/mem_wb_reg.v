module mem_wb_reg (
    input  wire        clk,
    input  wire        rst,

    // MEM-stage inputs
    input  wire        mem_valid,
    input  wire [31:0] mem_pc,
    input  wire [31:0] mem_forward_value,

    input  wire [1:0]  mem_addr_offset,
    input  wire [2:0]  mem_funct3,
    input  wire [4:0]  mem_rd,
    input  wire [1:0]  mem_wb_sel,

    input  wire        mem_reg_write,
    input  wire        mem_mem_read,

    // WB-stage outputs
    output reg         wb_valid,
    output reg  [31:0] wb_pc,
    output reg  [31:0] wb_forward_value,

    output reg  [1:0]  wb_addr_offset,
    output reg  [2:0]  wb_funct3,
    output reg  [4:0]  wb_rd,
    output reg  [1:0]  wb_wb_sel,

    output reg         wb_reg_write,
    output reg         wb_mem_read
);

    always @(posedge clk) begin

        if (rst) begin
            wb_valid     <= 1'b0;
            wb_reg_write <= 1'b0;
            wb_mem_read  <= 1'b0;
        end

        else begin
            wb_valid <= mem_valid;

            if (mem_valid) begin
                wb_pc            <= mem_pc;
                wb_forward_value <= mem_forward_value;

                wb_addr_offset   <= mem_addr_offset;
                wb_funct3        <= mem_funct3;
                wb_rd            <= mem_rd;
                wb_wb_sel        <= mem_wb_sel;

                wb_reg_write     <= mem_reg_write;
                wb_mem_read      <= mem_mem_read;
            end
        end

    end

endmodule