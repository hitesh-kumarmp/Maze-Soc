module tile_ram (
    input  wire        clk,

    // CPU port A
    input  wire        cpu_en,
    input  wire        cpu_we,
    input  wire [9:0]  cpu_addr,
    input  wire [7:0]  cpu_wdata,
    output reg  [7:0]  cpu_rdata,

    // VGA port B
    input  wire        vga_en,
    input  wire [9:0]  vga_addr,
    output reg  [7:0]  vga_rdata
);

    (* ram_style = "block" *)
    reg [7:0] tiles [0:1023];

    // Port A: CPU read/write
    always @(posedge clk) begin
        if (cpu_en) begin
            if (cpu_we)
                tiles[cpu_addr] <= cpu_wdata;

            cpu_rdata <= tiles[cpu_addr];
        end
    end

    // Port B: VGA read only
    always @(posedge clk) begin
        if (vga_en)
            vga_rdata <= tiles[vga_addr];
    end

endmodule