module pc_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,
    input  wire        redirect,
    input  wire [31:0] target,
    output reg  [31:0] pc
);

    always @(posedge clk) begin
        if (rst)
            pc <= 32'h00000000;
        else if (redirect)
            pc <= target;
        else if (!stall)
            pc <= pc + 32'd4;
    end

endmodule