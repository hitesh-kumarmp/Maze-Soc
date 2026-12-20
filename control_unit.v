module control_unit (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire       alu_illegal,

    output reg        reg_write,
    output reg        mem_read,
    output reg        mem_write,

    output reg  [1:0] alu_src_a,
    output reg        alu_src_b,
    output reg  [1:0] wb_sel,

    output reg        branch,
    output reg        jal,
    output reg        jalr,

    output reg        uses_rs1,
    output reg        uses_rs2,
    output reg        illegal
);

    localparam A_RS1  = 2'b00,
               A_PC   = 2'b01,
               A_ZERO = 2'b10;

    localparam B_RS2 = 1'b0,
               B_IMM = 1'b1;

    localparam WB_ALU = 2'b00,
               WB_MEM = 2'b01,
               WB_PC4 = 2'b10;

    always @(*) begin

        // Default: no architectural side effects
        reg_write = 1'b0;
        mem_read  = 1'b0;
        mem_write = 1'b0;

        alu_src_a = A_RS1;
        alu_src_b = B_RS2;
        wb_sel    = WB_ALU;

        branch    = 1'b0;
        jal       = 1'b0;
        jalr      = 1'b0;

        uses_rs1  = 1'b0;
        uses_rs2  = 1'b0;
        illegal   = alu_illegal;

        case (opcode)

            // R-type
            7'b0110011: begin
                reg_write = 1'b1;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;
            end

            // I-type arithmetic
            7'b0010011: begin
                reg_write = 1'b1;
                alu_src_b = B_IMM;
                uses_rs1  = 1'b1;
            end

            // LOAD
            7'b0000011: begin
                reg_write = 1'b1;
                mem_read  = 1'b1;
                alu_src_b = B_IMM;
                wb_sel    = WB_MEM;
                uses_rs1  = 1'b1;

                case (funct3)
                    3'b000, 3'b001, 3'b010,
                    3'b100, 3'b101: ;
                    default: illegal = 1'b1;
                endcase
            end

            // STORE
            7'b0100011: begin
                mem_write = 1'b1;
                alu_src_b = B_IMM;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;

                case (funct3)
                    3'b000, 3'b001, 3'b010: ;
                    default: illegal = 1'b1;
                endcase
            end

            // BRANCH
            7'b1100011: begin
                branch    = 1'b1;
                alu_src_a = A_PC;
                alu_src_b = B_IMM;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;

                case (funct3)
                    3'b000, 3'b001, 3'b100,
                    3'b101, 3'b110, 3'b111: ;
                    default: illegal = 1'b1;
                endcase
            end

            // JAL
            7'b1101111: begin
                reg_write = 1'b1;
                jal       = 1'b1;
                alu_src_a = A_PC;
                alu_src_b = B_IMM;
                wb_sel    = WB_PC4;
            end

            // JALR
            7'b1100111: begin
                reg_write = 1'b1;
                jalr      = 1'b1;
                alu_src_b = B_IMM;
                wb_sel    = WB_PC4;
                uses_rs1  = 1'b1;

                if (funct3 != 3'b000)
                    illegal = 1'b1;
            end

            // LUI
            7'b0110111: begin
                reg_write = 1'b1;
                alu_src_a = A_ZERO;
                alu_src_b = B_IMM;
            end

            // AUIPC
            7'b0010111: begin
                reg_write = 1'b1;
                alu_src_a = A_PC;
                alu_src_b = B_IMM;
            end

            default: illegal = 1'b1;

        endcase

        // Suppress side effects for illegal instructions
        if (illegal) begin
            reg_write = 1'b0;
            mem_read  = 1'b0;
            mem_write = 1'b0;
            branch    = 1'b0;
            jal       = 1'b0;
            jalr      = 1'b0;
            uses_rs1  = 1'b0;
            uses_rs2  = 1'b0;
        end

    end

endmodule