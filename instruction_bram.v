module instruction_bram #(
    parameter ADDR_WIDTH = 12,
    parameter INIT_FILE  = "firmware.hex"
)(
    input  wire        clk,
    input  wire        en,
    input  wire [31:0] addr,
    output reg  [31:0] instr
);

    localparam DEPTH = (1 << ADDR_WIDTH);

    (* ram_style = "block" *)
    reg [31:0] rom [0:DEPTH-1];

    initial begin
        $readmemh("C:/Users/hites/Downloads/maze_firmware.hex", rom);
    end

    always @(posedge clk) begin
        if (en)
            instr <= rom[addr[ADDR_WIDTH+1:2]];
    end

endmodule