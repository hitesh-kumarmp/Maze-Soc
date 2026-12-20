module maze_soc (
    input  wire        clk,
    input  wire [4:0]  buttons,
    input  wire [7:0]  switches,

    output wire [7:0]  leds,

    output wire        hdmi_clk,
    output wire [15:0] hdmi_data,
    output wire        hdmi_hsync,
    output wire        hdmi_vsync,
    output wire        hdmi_de,

    inout  wire        hdmi_scl,
    inout  wire        hdmi_sda
);

    // ========================================
    // RESET: SW7
    // ========================================

    (* ASYNC_REG = "TRUE" *)
    reg [2:0] reset_pipe = 3'b111;

    always @(posedge clk)
        reset_pipe <= {
            reset_pipe[1:0],
            switches[7]
        };

    wire rst = reset_pipe[2];

    // ========================================
    // BUTTON DEBOUNCING
    // ========================================

    (* ASYNC_REG = "TRUE" *)
    reg [4:0] btn_meta, btn_sync;

    reg [4:0] btn_candidate;
    reg [4:0] btn_filtered;

    reg [19:0] debounce_count;

    always @(posedge clk) begin

        if (rst) begin

            btn_meta       <= 0;
            btn_sync       <= 0;
            btn_candidate  <= 0;
            btn_filtered   <= 0;
            debounce_count <= 0;

        end

        else begin

            btn_meta <= buttons;
            btn_sync <= btn_meta;

            if (btn_sync != btn_candidate) begin

                btn_candidate  <= btn_sync;
                debounce_count <= 0;

            end

            else if (debounce_count < 20'd999999)
                debounce_count <= debounce_count + 1'b1;

            else
                btn_filtered <= btn_candidate;

        end

    end

    // ========================================
    // CPU BUS
    // ========================================

    wire        bus_en;
    wire [3:0]  bus_we;
    wire [31:0] bus_addr;
    wire [31:0] bus_wdata;
    wire [31:0] bus_rdata;

    wire halted;

    wire [31:0] cycle_count;
    wire [31:0] instr_count;
    wire [31:0] stall_count;
    wire [31:0] redirect_count;
    wire [31:0] forward_count;

    rv32_core #(
        .INIT_FILE(
            "C:/Users/hites/Downloads/maze_firmware.hex"
        ),
        .ENABLE_MMIO(1)
    ) u_cpu (
        .clk(clk),
        .rst(rst),

        .bus_en(bus_en),
        .bus_we(bus_we),
        .bus_addr(bus_addr),
        .bus_wdata(bus_wdata),
        .bus_rdata(bus_rdata),

        .halted(halted),
        .fault_pc(),

        .retire_valid(),
        .retire_pc(),
        .retire_we(),
        .retire_rd(),
        .retire_data(),

        .cycle_count(cycle_count),
        .instr_count(instr_count),
        .stall_count(stall_count),
        .redirect_count(redirect_count),
        .forward_count(forward_count)
    );

    // ========================================
    // BFS ACCELERATOR
    // ========================================

    wire        bfs_en;
    wire [3:0]  bfs_we;
    wire [7:0]  bfs_addr;
    wire [31:0] bfs_wdata;
    wire [31:0] bfs_rdata;

    bfs_engine u_bfs (
        .clk(clk),
        .rst(rst),

        .en(bfs_en),
        .we(bfs_we),
        .addr(bfs_addr),
        .wdata(bfs_wdata),
        .rdata(bfs_rdata)
    );

    // ========================================
    // ADV7511 CONFIGURATION
    // ========================================

    wire hdmi_ready;
    wire hdmi_error;

    adv7511_init u_hdmi_init (
        .clk(clk),
        .rst(rst),

        .scl(hdmi_scl),
        .sda(hdmi_sda),

        .ready(hdmi_ready),
        .error(hdmi_error)
    );

    // ========================================
    // HDMI VIDEO RENDERER
    // ========================================

    wire        vga_en;
    wire [9:0]  vga_addr;
    wire [7:0]  vga_rdata;

    wire frame_tick;

    hdmi_controller u_hdmi (
        .clk(clk),
        .rst(rst),

        .tile_en(vga_en),
        .tile_addr(vga_addr),
        .tile_data(vga_rdata),

        .hdmi_clk(hdmi_clk),
        .hdmi_data(hdmi_data),
        .hdmi_hsync(hdmi_hsync),
        .hdmi_vsync(hdmi_vsync),
        .hdmi_de(hdmi_de),

        .frame_tick(frame_tick)
    );

    // ========================================
    // MMIO CONTROLLER
    // ========================================

    wire [7:0] gpio_leds;

    mmio_controller u_mmio (
        .clk(clk),
        .rst(rst),

        .bus_en(bus_en),
        .bus_we(bus_we),
        .bus_addr(bus_addr),
        .bus_wdata(bus_wdata),
        .bus_rdata(bus_rdata),

        .buttons(btn_filtered),
        .switches(switches),
        .leds(gpio_leds),

        .cycle_count(cycle_count),
        .instr_count(instr_count),
        .stall_count(stall_count),
        .redirect_count(redirect_count),
        .forward_count(forward_count),

        .frame_tick(frame_tick),
        .vga_en(vga_en),
        .vga_addr(vga_addr),
        .vga_rdata(vga_rdata),

        .bfs_en(bfs_en),
        .bfs_we(bfs_we),
        .bfs_addr(bfs_addr),
        .bfs_wdata(bfs_wdata),
        .bfs_rdata(bfs_rdata)
    );

    // ========================================
    // DIAGNOSTIC LED OUTPUT
    // ========================================

    assign leds =
        halted      ? 8'hE1 :
        hdmi_error  ? 8'hA5 :
        !hdmi_ready ? 8'h80 :
                       gpio_leds;

endmodule