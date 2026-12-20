module vga_controller (
    input  wire       clk,
    input  wire       rst,

    output wire       tile_en,
    output wire [9:0] tile_addr,
    input  wire [7:0] tile_data,

    output reg [3:0]  vga_r,
    output reg [3:0]  vga_g,
    output reg [3:0]  vga_b,

    output reg        hsync,
    output reg        vsync,
    output reg        frame_tick
);

    reg [1:0] pixel_div;

    wire pixel_tick = (pixel_div == 2'b11);

    always @(posedge clk) begin
        if (rst)
            pixel_div <= 0;
        else
            pixel_div <= pixel_div + 1;
    end

    reg [9:0] h_count;
    reg [9:0] v_count;

    reg [4:0] tile_x;
    reg [4:0] tile_y;

    reg [3:0] sub_x;
    reg [3:0] sub_y;

    wire inside_maze =
        (h_count >= 96) &&
        (h_count < 544) &&
        (v_count >= 16) &&
        (v_count < 464);

    assign tile_en   = pixel_tick && inside_maze && !rst;
    assign tile_addr = {tile_y, tile_x};

    reg inside_d;
    reg grid_d;

    always @(posedge clk) begin

        if (rst) begin

            h_count <= 0;
            v_count <= 0;

            tile_x <= 0;
            tile_y <= 0;
            sub_x  <= 0;
            sub_y  <= 0;

            hsync <= 1;
            vsync <= 1;

            inside_d   <= 0;
            grid_d     <= 0;
            frame_tick <= 0;

        end

        else begin

            frame_tick <= 0;

            if (pixel_tick) begin

                hsync <= !(
                    h_count >= 656 &&
                    h_count < 752
                );

                vsync <= !(
                    v_count >= 490 &&
                    v_count < 492
                );

                inside_d <= inside_maze;

                grid_d <= (sub_x == 0 || sub_y == 0);

                if (h_count == 95) begin
                    tile_x <= 0;
                    sub_x  <= 0;
                end

                else if (h_count >= 96 &&
                         h_count < 544) begin

                    if (sub_x == 13) begin
                        sub_x  <= 0;
                        tile_x <= tile_x + 1;
                    end
                    else
                        sub_x <= sub_x + 1;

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
                            tile_y <= tile_y + 1;
                        end
                        else
                            sub_y <= sub_y + 1;

                    end

                    if (v_count == 524) begin
                        v_count    <= 0;
                        frame_tick <= 1;
                    end
                    else
                        v_count <= v_count + 1;

                end
                else
                    h_count <= h_count + 1;

            end
        end
    end

    always @(*) begin

        vga_r = 0;
        vga_g = 0;
        vga_b = 0;

        if (inside_d) begin

            case (tile_data)

                // Empty
                8'd0: begin
                    vga_r = 4'h1;
                    vga_g = 4'h2;
                    vga_b = 4'h3;
                end

                // Wall
                8'd1: begin
                    vga_r = 4'h4;
                    vga_g = 4'h6;
                    vga_b = 4'h8;
                end

                // Player
                8'd2: begin
                    vga_r = 4'h0;
                    vga_g = 4'hC;
                    vga_b = 4'hF;
                end

                // Goal
                8'd3: begin
                    vga_r = 4'h2;
                    vga_g = 4'hF;
                    vga_b = 4'h3;
                end

                // BFS hint
                8'd4: begin
                    vga_r = 4'hF;
                    vga_g = 4'hC;
                    vga_b = 4'h0;
                end

                default: begin
                    vga_r = 0;
                    vga_g = 0;
                    vga_b = 0;
                end

            endcase

            if (grid_d) begin
                vga_r = vga_r >> 1;
                vga_g = vga_g >> 1;
                vga_b = vga_b >> 1;
            end

        end
    end

endmodule