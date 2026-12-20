module mmio_controller (
    input  wire        clk,
    input  wire        rst,

    // CPU bus
    input  wire        bus_en,
    input  wire [3:0]  bus_we,
    input  wire [31:0] bus_addr,
    input  wire [31:0] bus_wdata,
    output reg  [31:0] bus_rdata,

    // ZedBoard GPIO
    input  wire [4:0]  buttons,
    input  wire [7:0]  switches,
    output reg  [7:0]  leds,

    // Performance counters
    input wire [31:0] cycle_count,
    input wire [31:0] instr_count,
    input wire [31:0] stall_count,
    input wire [31:0] redirect_count,
    input wire [31:0] forward_count,

    // VGA interface
    input  wire        frame_tick,
    input  wire        vga_en,
    input  wire [9:0]  vga_addr,
    output wire [7:0]  vga_rdata,

    // BFS interface
    output wire        bfs_en,
    output wire [3:0]  bfs_we,
    output wire [7:0]  bfs_addr,
    output wire [31:0] bfs_wdata,
    input  wire [31:0] bfs_rdata
);

    // ========================================
    // GPIO SYNCHRONIZATION
    // ========================================

    (* ASYNC_REG = "TRUE" *)
    reg [4:0] btn_meta, btn_sync;

    (* ASYNC_REG = "TRUE" *)
    reg [7:0] sw_meta, sw_sync;

    always @(posedge clk) begin
        if (rst) begin
            btn_meta <= 0;
            btn_sync <= 0;
            sw_meta  <= 0;
            sw_sync  <= 0;
        end
        else begin
            btn_meta <= buttons;
            btn_sync <= btn_meta;

            sw_meta <= switches;
            sw_sync <= sw_meta;
        end
    end

    // ========================================
    // ADDRESS DECODING
    // ========================================

    wire dmem_sel =
        (bus_addr >= 32'h10000000) &&
        (bus_addr <  32'h10004000);

    wire gpio_sel =
        (bus_addr >= 32'h40000000) &&
        (bus_addr <  32'h40000200);

    wire tile_sel =
        (bus_addr >= 32'h40001000) &&
        (bus_addr <  32'h40002000);

    wire bfs_sel =
        (bus_addr >= 32'h40002000) &&
        (bus_addr <  32'h40002100);

    // ========================================
    // DATA BRAM
    // ========================================

    wire [31:0] dmem_rdata;

    data_bram #(
        .ADDR_WIDTH(12)
    ) u_dmem (
        .clk(clk),
        .en(bus_en && dmem_sel && !rst),
        .we(bus_we),
        .addr(bus_addr),
        .wd(bus_wdata),
        .rd(dmem_rdata)
    );

    // ========================================
    // 32x32 TILE RAM
    // ========================================

    wire [7:0] tile_rdata;

    tile_ram u_tile_ram (
        .clk(clk),

        .cpu_en(bus_en && tile_sel && !rst),
        .cpu_we(bus_we[0]),
        .cpu_addr(bus_addr[11:2]),
        .cpu_wdata(bus_wdata[7:0]),
        .cpu_rdata(tile_rdata),

        .vga_en(vga_en),
        .vga_addr(vga_addr),
        .vga_rdata(vga_rdata)
    );

    // ========================================
    // BFS BUS
    // ========================================

    assign bfs_en    = bus_en && bfs_sel && !rst;
    assign bfs_we    = bfs_en ? bus_we : 4'b0;
    assign bfs_addr  = bus_addr[7:0];
    assign bfs_wdata = bus_wdata;

    // ========================================
    // FPS COUNTER
    // ========================================

    reg [26:0] second_counter;
    reg [31:0] frame_counter;
    reg [31:0] fps;

    always @(posedge clk) begin
        if (rst) begin
            second_counter <= 0;
            frame_counter  <= 0;
            fps            <= 0;
        end
        else begin

            if (second_counter == 27'd99999999) begin

                second_counter <= 0;
                fps <= frame_counter + {31'b0, frame_tick};
                frame_counter <= 0;

            end
            else begin
                second_counter <= second_counter + 1;

                if (frame_tick)
                    frame_counter <= frame_counter + 1;
            end

        end
    end

    // ========================================
    // SYNCHRONOUS MMIO READ / WRITE
    // ========================================

    reg [31:0] peripheral_rdata;

    localparam SRC_NONE = 2'b00,
               SRC_DMEM = 2'b01,
               SRC_TILE = 2'b10,
               SRC_MMIO = 2'b11;

    reg [1:0] read_source;

    always @(posedge clk) begin

        if (rst) begin
            leds             <= 0;
            peripheral_rdata <= 0;
            read_source      <= SRC_NONE;
        end

        else if (bus_en) begin

            if (dmem_sel)
                read_source <= SRC_DMEM;

            else if (tile_sel)
                read_source <= SRC_TILE;

            else if (gpio_sel) begin

                read_source <= SRC_MMIO;

                case ({bus_addr[11:2], 2'b00})

                    12'h000:
                        peripheral_rdata <= {27'b0, btn_sync};

                    12'h004:
                        peripheral_rdata <= {24'b0, sw_sync};

                    12'h008: begin

                        peripheral_rdata <= {24'b0, leds};

                        if (bus_we[0])
                            leds <= bus_wdata[7:0];
                    end

                    12'h00C:
                        peripheral_rdata <= cycle_count;

                    12'h010:
                        peripheral_rdata <= fps;

                    12'h100:
                        peripheral_rdata <= cycle_count;

                    12'h104:
                        peripheral_rdata <= instr_count;

                    12'h108:
                        peripheral_rdata <= stall_count;

                    12'h10C:
                        peripheral_rdata <= redirect_count;

                    12'h110:
                        peripheral_rdata <= forward_count;

                    default:
                        peripheral_rdata <= 32'b0;

                endcase
            end

            else if (bfs_sel) begin
                read_source      <= SRC_MMIO;
                peripheral_rdata <= bfs_rdata;
            end

            else
                read_source <= SRC_NONE;

        end
    end

    // ========================================
    // READ RESPONSE MULTIPLEXER
    // ========================================

    always @(*) begin
        case (read_source)

            SRC_DMEM: bus_rdata = dmem_rdata;

            SRC_TILE: bus_rdata = {24'b0, tile_rdata};

            SRC_MMIO: bus_rdata = peripheral_rdata;

            default:  bus_rdata = 32'b0;

        endcase
    end

endmodule