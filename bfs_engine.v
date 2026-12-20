module bfs_engine (
    input  wire        clk,
    input  wire        rst,

    input  wire        en,
    input  wire [3:0]  we,
    input  wire [7:0]  addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    localparam [1023:0] NOT_LEFT =
        {32{32'hFFFFFFFE}};

    localparam [1023:0] NOT_RIGHT =
        {32{32'h7FFFFFFF}};

    reg [1023:0] walls;
    reg [1023:0] visited;
    reg [1023:0] frontier;

    reg [9:0] start_tile;
    reg [9:0] goal_tile;
    reg [9:0] next_tile;

    reg [10:0] distance;
    reg [10:0] depth;

    reg [31:0] bfs_cycles;

    reg busy;
    reg done;
    reg reachable;

    // ========================================
    // PARALLEL NEIGHBOUR EXPANSION
    // ========================================

    wire [1023:0] north = frontier >> 32;
    wire [1023:0] south = frontier << 32;

    wire [1023:0] east =
        (frontier & NOT_RIGHT) << 1;

    wire [1023:0] west =
        (frontier & NOT_LEFT) >> 1;

    wire [1023:0] next_frontier =
        (north | south | east | west) &
        ~walls & ~visited;

    // ========================================
    // HIERARCHICAL FRONTIER REDUCTION
    // ========================================

    (* keep = "true" *)
    wire [31:0] row_nonempty;

    genvar row_idx;

    generate
        for (row_idx = 0; row_idx < 32;
             row_idx = row_idx + 1) begin : GEN_REDUCE

            assign row_nonempty[row_idx] =
                |next_frontier[row_idx*32 +: 32];

        end
    endgenerate

    wire frontier_empty = ~(|row_nonempty);

    wire start_reached = next_frontier[start_tile];

    // ========================================
    // NEXT MOVE SELECTION
    // ========================================

    wire [9:0] north_id = start_tile - 10'd32;
    wire [9:0] south_id = start_tile + 10'd32;
    wire [9:0] west_id  = start_tile - 10'd1;
    wire [9:0] east_id  = start_tile + 10'd1;

    reg [9:0] hint;

    always @(*) begin

        hint = start_tile;

        if (start_tile[9:5] != 5'd0 &&
            frontier[north_id])
            hint = north_id;

        else if (start_tile[9:5] != 5'd31 &&
                 frontier[south_id])
            hint = south_id;

        else if (start_tile[4:0] != 5'd0 &&
                 frontier[west_id])
            hint = west_id;

        else if (start_tile[4:0] != 5'd31 &&
                 frontier[east_id])
            hint = east_id;

    end

    // ========================================
    // BFS CONTROLLER
    // ========================================

    always @(posedge clk) begin

        if (rst) begin

            walls      <= 1024'b0;
            visited    <= 1024'b0;
            frontier   <= 1024'b0;

            start_tile <= 10'b0;
            goal_tile  <= 10'b0;
            next_tile  <= 10'b0;

            distance   <= 11'b0;
            depth      <= 11'b0;
            bfs_cycles <= 32'b0;

            busy       <= 1'b0;
            done       <= 1'b0;
            reachable  <= 1'b0;

        end

        else begin

            // ====================================
            // MMIO CONFIGURATION
            // ====================================

            if (en && (we == 4'b1111) && !busy) begin

                case (addr)

                    8'h00: begin

                        if (wdata[0]) begin

                            depth      <= 11'b0;
                            distance   <= 11'b0;
                            bfs_cycles <= 32'b0;

                            reachable  <= 1'b0;
                            done       <= 1'b0;

                            next_tile  <= start_tile;

                            frontier <=
                                1024'b1 << goal_tile;

                            visited <=
                                1024'b1 << goal_tile;

                            if (walls[start_tile] ||
                                walls[goal_tile]) begin

                                busy <= 1'b0;
                                done <= 1'b1;

                            end

                            else if (start_tile ==
                                     goal_tile) begin

                                reachable <= 1'b1;
                                done      <= 1'b1;
                                busy      <= 1'b0;

                            end

                            else begin

                                busy <= 1'b1;

                            end

                        end

                    end

                    8'h04:
                        start_tile <= wdata[9:0];

                    8'h08:
                        goal_tile <= wdata[9:0];

                    default: begin

                        if (addr >= 8'h80)
                            walls[
                                {addr[6:2], 5'b0} +: 32
                            ] <= wdata;

                    end

                endcase

            end

            // ====================================
            // PARALLEL BFS EXECUTION
            // ====================================

            if (busy) begin

                bfs_cycles <= bfs_cycles + 32'd1;

                // Update independently of termination.
                // Removes the termination reduction from
                // the clock enables of the large registers.

                frontier <= next_frontier;

                visited <= visited | next_frontier;

                // =================================
                // TERMINATION CONTROL
                // =================================

                if (start_reached) begin

                    distance  <= depth + 11'd1;
                    next_tile <= hint;

                    reachable <= 1'b1;
                    busy      <= 1'b0;
                    done      <= 1'b1;

                end

                else if (frontier_empty) begin

                    reachable <= 1'b0;
                    busy      <= 1'b0;
                    done      <= 1'b1;

                end

                else begin

                    depth <= depth + 11'd1;

                end

            end

        end

    end

    // ========================================
    // MMIO READ INTERFACE
    // ========================================

    always @(*) begin

        case (addr)

            8'h04:
                rdata = {22'b0, start_tile};

            8'h08:
                rdata = {22'b0, goal_tile};

            8'h0C:
                rdata = {29'b0, reachable, done, busy};

            8'h10:
                rdata = {21'b0, distance};

            8'h14:
                rdata = {22'b0, next_tile};

            8'h18:
                rdata = bfs_cycles;

            default: begin

                if (addr >= 8'h80)
                    rdata = walls[
                        {addr[6:2], 5'b0} +: 32
                    ];
                else
                    rdata = 32'b0;

            end

        endcase

    end

endmodule