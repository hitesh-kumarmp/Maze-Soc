module branch_unit (
    input  wire        valid,
    input  wire        branch,
    input  wire        jal,
    input  wire        jalr,

    input  wire [2:0]  funct3,
    input  wire [31:0] rs1_data,
    input  wire [31:0] rs2_data,
    input  wire [31:0] alu_result,

    output wire        taken,
    output wire [31:0] target,
    output wire        misaligned
);

    reg condition_met;

    always @(*) begin
        case (funct3)
            3'b000: condition_met = (rs1_data == rs2_data);
            3'b001: condition_met = (rs1_data != rs2_data);
            3'b100: condition_met = ($signed(rs1_data) < 
                                    $signed(rs2_data));
            3'b101: condition_met = ($signed(rs1_data) >= 
                                    $signed(rs2_data));
            3'b110: condition_met = (rs1_data < rs2_data);
            3'b111: condition_met = (rs1_data >= rs2_data);

            default: condition_met = 1'b0;
        endcase
    end

    assign taken = valid && 
                   (jal || jalr || (branch && condition_met));

    assign target = jalr ? {alu_result[31:1], 1'b0}
                         : alu_result;

    assign misaligned = taken && (target[1:0] != 2'b00);

endmodule