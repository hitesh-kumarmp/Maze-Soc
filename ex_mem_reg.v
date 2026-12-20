module ex_mem_reg (
    input  wire        clk,
    input  wire        rst,

    // EX-stage inputs
    input  wire        ex_valid,
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_alu_result,
    input  wire [31:0] ex_forward_value,
    input  wire [31:0] ex_store_data,
    input  wire [3:0]  ex_byte_en,

    input  wire [4:0]  ex_rd,
    input  wire [2:0]  ex_funct3,
    input  wire [1:0]  ex_wb_sel,

    input  wire        ex_reg_write,
    input  wire        ex_mem_read,
    input  wire        ex_mem_write,

    // MEM-stage outputs
    output reg         mem_valid,
    output reg  [31:0] mem_pc,
    output reg  [31:0] mem_alu_result,
    output reg  [31:0] mem_forward_value,
    output reg  [31:0] mem_store_data,
    output reg  [3:0]  mem_byte_en,

    output reg  [4:0]  mem_rd,
    output reg  [2:0]  mem_funct3,
    output reg  [1:0]  mem_wb_sel,

    output reg         mem_reg_write,
    output reg         mem_mem_read,
    output reg         mem_mem_write
);

    always @(posedge clk) begin

        if (rst) begin
            mem_valid     <= 1'b0;
            mem_reg_write <= 1'b0;
            mem_mem_read  <= 1'b0;
            mem_mem_write <= 1'b0;
            mem_byte_en   <= 4'b0;
        end

        else begin
            mem_valid <= ex_valid;

            if (ex_valid) begin
                mem_pc            <= ex_pc;
                mem_alu_result    <= ex_alu_result;
                mem_forward_value <= ex_forward_value;
                mem_store_data    <= ex_store_data;
                mem_byte_en       <= ex_byte_en;

                mem_rd            <= ex_rd;
                mem_funct3        <= ex_funct3;
                mem_wb_sel        <= ex_wb_sel;

                mem_reg_write     <= ex_reg_write;
                mem_mem_read      <= ex_mem_read;
                mem_mem_write     <= ex_mem_write;
            end
        end

    end

endmodule