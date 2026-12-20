module hdmi_controller (
    input  wire        clk,
    input  wire        rst,

    output wire        tile_en,
    output wire [9:0]  tile_addr,
    input  wire [7:0]  tile_data,

    output reg         hdmi_clk,
    output reg  [15:0] hdmi_data,
    output reg         hdmi_hsync,
    output reg         hdmi_vsync,
    output reg         hdmi_de,

    output reg         frame_tick
);

    // 100 MHz system clock
    // 25 MHz pixel clock

    reg [1:0] pixel_div;

    wire pixel_tick = (pixel_div == 2'd2);

    always @(posedge clk) begin
        if (rst) begin
            pixel_div <= 0;
            hdmi_clk  <= 0;
        end
        else begin
            pixel_div <= pixel_div + 1'b1;

            hdmi_clk <=
                (pixel_div == 2'd1) ||
                (pixel_div == 2'd2);
        end
    end

    // 640 x 480 video timing

    reg [9:0] h_count;
    reg [9:0] v_count;

    reg [4:0] tile_x;
    reg [4:0] tile_y;

    reg [3:0] sub_x;
    reg [3:0] sub_y;

    wire active_video =
        (h_count < 640) &&
        (v_count < 480);

    wire inside_maze =
        (h_count >= 96)  &&
        (h_count < 544)  &&
        (v_count >= 16)  &&
        (v_count < 464);

    assign tile_en =
        pixel_tick && inside_maze && !rst;

    assign tile_addr = {tile_y, tile_x};

    reg inside_d;
    reg grid_d;
    reg odd_d;
    reg de_d;
    reg hs_d;
    reg vs_d;

    // ========================================
    // RASTER AND TILE ADDRESS GENERATION
    // ========================================

    always @(posedge clk) begin

        if (rst) begin

            h_count <= 0;
            v_count <= 0;

            tile_x <= 0;
            tile_y <= 0;

            sub_x <= 0;
            sub_y <= 0;

            inside_d <= 0;
            grid_d   <= 0;
            odd_d    <= 0;
            de_d     <= 0;
            hs_d     <= 1;
            vs_d     <= 1;

            frame_tick <= 0;

        end
        else begin

            frame_tick <= 0;

            if (pixel_tick) begin

                hs_d <= !(
                    h_count >= 656 &&
                    h_count < 752
                );

                vs_d <= !(
                    v_count >= 490 &&
                    v_count < 492
                );

                de_d     <= active_video;
                inside_d <= inside_maze;
                odd_d    <= h_count[0];

                grid_d <=
                    (sub_x == 0) ||
                    (sub_y == 0);

                if (h_count == 95) begin
                    tile_x <= 0;
                    sub_x  <= 0;
                end

                else if (inside_maze) begin

                    if (sub_x == 13) begin
                        sub_x  <= 0;
                        tile_x <= tile_x + 1'b1;
                    end
                    else
                        sub_x <= sub_x + 1'b1;

                end

                if (h_count == 799) begin

                    h_count <= 0;

                    if (v_count == 15) begin
                        tile_y <= 0;
                        sub_y  <= 0;
                    end

                    else if (v_count >= 16 &&
                             v_count < 464) begin

                        if (sub_y == 13) begin
                            sub_y  <= 0;
                            tile_y <= tile_y + 1'b1;
                        end
                        else
                            sub_y <= sub_y + 1'b1;

                    end

                    if (v_count == 524) begin
                        v_count    <= 0;
                        frame_tick <= 1;
                    end
                    else
                        v_count <= v_count + 1'b1;

                end
                else
                    h_count <= h_count + 1'b1;

            end

        end

    end

    // ========================================
    // YCbCr COLOUR PALETTE
    // BT.601 LIMITED RANGE
    // ========================================

    reg [7:0] y_value;
    reg [7:0] cb_value;
    reg [7:0] cr_value;

    always @(*) begin

        // Black background
        y_value  = 8'd16;
        cb_value = 8'd128;
        cr_value = 8'd128;

        if (inside_d) begin

            case (tile_data)

                // Empty
                8'd0: begin
                    y_value  = 8'd42;
                    cb_value = 8'd138;
                    cr_value = 8'd119;
                end

                // Wall
                8'd1: begin
                    y_value  = 8'd98;
                    cb_value = 8'd148;
                    cr_value = 8'd111;
                end

                // Player - cyan
                8'd2: begin
                    y_value  = 8'd145;
                    cb_value = 8'd180;
                    cr_value = 8'd35;
                end

                // Goal - green
                8'd3: begin
                    y_value  = 8'd158;
                    cb_value = 8'd71;
                    cr_value = 8'd46;
                end

                // BFS hint - yellow
                8'd4: begin
                    y_value  = 8'd184;
                    cb_value = 8'd31;
                    cr_value = 8'd165;
                end

                default: begin
                    y_value  = 8'd16;
                    cb_value = 8'd128;
                    cr_value = 8'd128;
                end

            endcase

            // Darken tile borders
            if (grid_d)
                y_value =
                    8'd16 +
                    ((y_value - 8'd16) >> 1);

        end

    end

    // ========================================
    // HDMI PARALLEL VIDEO OUTPUT
    // ========================================
    //
    // Even pixel: {Cb, Y}
    // Odd pixel:  {Cr, Y}
    //
    // Launch data at falling pixel-clock edge
    // for capture at the following rising edge.

    always @(posedge clk) begin

        if (rst) begin

            hdmi_data  <= 16'h8010;
            hdmi_hsync <= 1;
            hdmi_vsync <= 1;
            hdmi_de    <= 0;

        end

        else if (pixel_div == 2'd3) begin

            hdmi_hsync <= hs_d;
            hdmi_vsync <= vs_d;
            hdmi_de    <= de_d;

            if (de_d) begin

                if (odd_d)
                    hdmi_data <= {cr_value, y_value};
                else
                    hdmi_data <= {cb_value, y_value};

            end

            else
                hdmi_data <= 16'h8010;

        end

    end

endmodule