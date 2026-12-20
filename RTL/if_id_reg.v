module if_id_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,
    input  wire        flush,

    input  wire        if_valid,
    input  wire [31:0] if_pc,

    output reg         id_valid,
    output reg  [31:0] id_pc
);

    always @(posedge clk) begin
        if (rst) begin
            id_valid <= 1'b0;
            id_pc    <= 32'b0;
        end

        else if (flush) begin
            id_valid <= 1'b0;
        end

        else if (!stall) begin
            id_valid <= if_valid;
            id_pc    <= if_pc;
        end
    end

endmodule