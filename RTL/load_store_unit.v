module load_store_unit (
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [2:0]  funct3,
    input  wire [1:0]  addr_offset,

    input  wire [31:0] store_data,
    input  wire [31:0] mem_data,

    output reg  [3:0]  byte_en,
    output reg  [31:0] aligned_wdata,
    output reg  [31:0] load_data,
    output reg         misaligned
);

    wire [31:0] shifted_data;

    assign shifted_data = mem_data >> {addr_offset, 3'b000};

    always @(*) begin

        byte_en       = 4'b0000;
        aligned_wdata = 32'b0;
        load_data     = 32'b0;
        misaligned    = 1'b0;

        // Store operations
        if (mem_write) begin
            case (funct3)

                // SB
                3'b000: begin
                    byte_en = 4'b0001 << addr_offset;

                    aligned_wdata = {24'b0, store_data[7:0]}
                                    << {addr_offset, 3'b000};
                end

                // SH
                3'b001: begin
                    misaligned = addr_offset[0];

                    byte_en = 4'b0011 << addr_offset;

                    aligned_wdata = {16'b0, store_data[15:0]}
                                    << {addr_offset, 3'b000};
                end

                // SW
                3'b010: begin
                    misaligned    = (addr_offset != 2'b00);
                    byte_en       = 4'b1111;
                    aligned_wdata = store_data;
                end

                default: byte_en = 4'b0000;

            endcase
        end

        // Load operations
        if (mem_read) begin
            case (funct3)

                // LB
                3'b000:
                    load_data = {{24{shifted_data[7]}},
                                  shifted_data[7:0]};

                // LH
                3'b001: begin
                    misaligned = addr_offset[0];

                    load_data = {{16{shifted_data[15]}},
                                  shifted_data[15:0]};
                end

                // LW
                3'b010: begin
                    misaligned = (addr_offset != 2'b00);
                    load_data  = mem_data;
                end

                // LBU
                3'b100:
                    load_data = {24'b0, shifted_data[7:0]};

                // LHU
                3'b101: begin
                    misaligned = addr_offset[0];
                    load_data  = {16'b0, shifted_data[15:0]};
                end

                default: load_data = 32'b0;

            endcase
        end

        if (misaligned) begin
            byte_en   = 4'b0000;
            load_data = 32'b0;
        end

    end

endmodule