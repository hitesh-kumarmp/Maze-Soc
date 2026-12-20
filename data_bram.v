module data_bram #(
    parameter ADDR_WIDTH = 12
)(
    input  wire        clk,
    input  wire        en,
    input  wire [3:0]  we,

    input  wire [31:0] addr,
    input  wire [31:0] wd,
    output reg  [31:0] rd
);

    localparam DEPTH = (1 << ADDR_WIDTH);

    (* ram_style = "block" *)
    reg [31:0] ram [0:DEPTH-1];

    wire [ADDR_WIDTH-1:0] word_addr;

    assign word_addr = addr[ADDR_WIDTH+1:2];

    integer i;

    always @(posedge clk) begin
        if (en) begin

            for (i = 0; i < 4; i = i + 1) begin
                if (we[i])
                    ram[word_addr][8*i +: 8] <= wd[8*i +: 8];
            end

            rd <= ram[word_addr];

        end
    end

endmodule