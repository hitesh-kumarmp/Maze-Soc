`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.12.2026 10:53:41
// Design Name: 
// Module Name: alu
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] result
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
        case (alu_op)
            ADD:  result = a + b;
            SUB:  result = a - b;
            SLL:  result = a << b[4:0];
            SLT:  result = {31'b0, ($signed(a) < $signed(b))};
            SLTU: result = {31'b0, (a < b)};
            XOR:  result = a ^ b;
            SRL:  result = a >> b[4:0];
            SRA:  result = $signed(a) >>> b[4:0];
            OR:   result = a | b;
            AND:  result = a & b;
            default: result = 32'b0;
        endcase
    end

endmodule