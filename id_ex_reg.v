module id_ex_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        flush,

    // ID-stage datapath
    input  wire        id_valid,
    input  wire [31:0] id_pc,
    input  wire [31:0] id_rs1_data,
    input  wire [31:0] id_rs2_data,
    input  wire [31:0] id_imm,

    input  wire [4:0]  id_rs1,
    input  wire [4:0]  id_rs2,
    input  wire [4:0]  id_rd,
    input  wire [2:0]  id_funct3,

    // ID-stage control
    input  wire [3:0]  id_alu_op,
    input  wire [1:0]  id_alu_src_a,
    input  wire        id_alu_src_b,
    input  wire [1:0]  id_wb_sel,

    input  wire        id_reg_write,
    input  wire        id_mem_read,
    input  wire        id_mem_write,

    input  wire        id_branch,
    input  wire        id_jal,
    input  wire        id_jalr,

    input  wire        id_uses_rs1,
    input  wire        id_uses_rs2,
    input  wire        id_illegal,

    // EX-stage datapath
    output reg         ex_valid,
    output reg  [31:0] ex_pc,
    output reg  [31:0] ex_rs1_data,
    output reg  [31:0] ex_rs2_data,
    output reg  [31:0] ex_imm,

    output reg  [4:0]  ex_rs1,
    output reg  [4:0]  ex_rs2,
    output reg  [4:0]  ex_rd,
    output reg  [2:0]  ex_funct3,

    // EX-stage control
    output reg  [3:0]  ex_alu_op,
    output reg  [1:0]  ex_alu_src_a,
    output reg         ex_alu_src_b,
    output reg  [1:0]  ex_wb_sel,

    output reg         ex_reg_write,
    output reg         ex_mem_read,
    output reg         ex_mem_write,

    output reg         ex_branch,
    output reg         ex_jal,
    output reg         ex_jalr,

    output reg         ex_uses_rs1,
    output reg         ex_uses_rs2,
    output reg         ex_illegal
);

    always @(posedge clk) begin

        if (rst || flush) begin
            ex_valid     <= 1'b0;

            ex_reg_write <= 1'b0;
            ex_mem_read  <= 1'b0;
            ex_mem_write <= 1'b0;

            ex_branch    <= 1'b0;
            ex_jal       <= 1'b0;
            ex_jalr      <= 1'b0;

            ex_uses_rs1  <= 1'b0;
            ex_uses_rs2  <= 1'b0;
            ex_illegal   <= 1'b0;
        end

        else begin
            ex_valid <= id_valid;

            if (id_valid) begin
                ex_pc        <= id_pc;
                ex_rs1_data  <= id_rs1_data;
                ex_rs2_data  <= id_rs2_data;
                ex_imm       <= id_imm;

                ex_rs1       <= id_rs1;
                ex_rs2       <= id_rs2;
                ex_rd        <= id_rd;
                ex_funct3    <= id_funct3;

                ex_alu_op    <= id_alu_op;
                ex_alu_src_a <= id_alu_src_a;
                ex_alu_src_b <= id_alu_src_b;
                ex_wb_sel    <= id_wb_sel;

                ex_reg_write <= id_reg_write;
                ex_mem_read  <= id_mem_read;
                ex_mem_write <= id_mem_write;

                ex_branch    <= id_branch;
                ex_jal       <= id_jal;
                ex_jalr      <= id_jalr;

                ex_uses_rs1  <= id_uses_rs1;
                ex_uses_rs2  <= id_uses_rs2;
                ex_illegal   <= id_illegal;
            end
        end

    end

endmodule