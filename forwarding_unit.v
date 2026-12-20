module forwarding_unit (
    input  wire       ex_valid,
    input  wire [4:0] ex_rs1,
    input  wire [4:0] ex_rs2,
    input  wire       ex_uses_rs1,
    input  wire       ex_uses_rs2,

    input  wire       mem_valid,
    input  wire       mem_reg_write,
    input  wire       mem_read,
    input  wire [4:0] mem_rd,

    input  wire       wb_valid,
    input  wire       wb_reg_write,
    input  wire [4:0] wb_rd,

    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b
);

    localparam F_NONE = 2'b00,
               F_MEM  = 2'b10,
               F_WB   = 2'b01;

    wire mem_producer = mem_valid && mem_reg_write &&
                        (mem_rd != 5'b0);

    wire wb_producer = wb_valid && wb_reg_write &&
                       (wb_rd != 5'b0);

    always @(*) begin
        forward_a = F_NONE;
        forward_b = F_NONE;

        // RS1 forwarding
        if (ex_valid && ex_uses_rs1) begin

            if (mem_producer && (mem_rd == ex_rs1)) begin
                if (!mem_read)
                    forward_a = F_MEM;
            end
            else if (wb_producer && (wb_rd == ex_rs1))
                forward_a = F_WB;

        end

        // RS2 forwarding
        if (ex_valid && ex_uses_rs2) begin

            if (mem_producer && (mem_rd == ex_rs2)) begin
                if (!mem_read)
                    forward_b = F_MEM;
            end
            else if (wb_producer && (wb_rd == ex_rs2))
                forward_b = F_WB;

        end
    end

endmodule