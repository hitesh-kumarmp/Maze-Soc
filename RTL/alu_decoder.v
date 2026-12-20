`timescale 1ns / 1ps
module alu_decoder (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg  [3:0] alu_op,
    output reg        illegal
);

    localparam ADD  = 4'h0,
               SUB  = 4'h1,
               SLL  = 4'h2,
               SLT  = 4'h3,
               SLTU = 4'h4,
               XOR  = 4'h5,
               SRL  = 4'h6,
               SRA  = 4'h7,
               OR   = 4'h8,
               AND  = 4'h9;

    always @(*) begin
        alu_op  = ADD;
        illegal = 1'b0;

        case (opcode)

            // R-type
            7'b0110011: begin
                case ({funct7, funct3})
                    10'b0000000_000: alu_op = ADD;
                    10'b0100000_000: alu_op = SUB;
                    10'b0000000_001: alu_op = SLL;
                    10'b0000000_010: alu_op = SLT;
                    10'b0000000_011: alu_op = SLTU;
                    10'b0000000_100: alu_op = XOR;
                    10'b0000000_101: alu_op = SRL;
                    10'b0100000_101: alu_op = SRA;
                    10'b0000000_110: alu_op = OR;
                    10'b0000000_111: alu_op = AND;
                    default: illegal = 1'b1;
                endcase
            end

            // I-type arithmetic
            7'b0010011: begin
                case (funct3)
                    3'b000: alu_op = ADD;
                    3'b010: alu_op = SLT;
                    3'b011: alu_op = SLTU;
                    3'b100: alu_op = XOR;
                    3'b110: alu_op = OR;
                    3'b111: alu_op = AND;

                    3'b001: begin
                        alu_op  = SLL;
                        illegal = (funct7 != 7'b0000000);
                    end

                    3'b101: begin
                        case (funct7)
                            7'b0000000: alu_op = SRL;
                            7'b0100000: alu_op = SRA;
                            default: illegal = 1'b1;
                        endcase
                    end
                endcase
            end

            // Address and target calculations
            7'b0000011,  // LOAD
            7'b0100011,  // STORE
            7'b1100011,  // BRANCH
            7'b1101111,  // JAL
            7'b1100111,  // JALR
            7'b0110111,  // LUI
            7'b0010111:  // AUIPC
                alu_op = ADD;

            default: illegal = 1'b1;

        endcase
    end

endmodule