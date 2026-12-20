module adv7511_init (
    input  wire clk,
    input  wire rst,

    inout  wire scl,
    inout  wire sda,

    output reg  ready,
    output reg  error
);

    // Open-drain I2C outputs

    reg scl_low;
    reg sda_low;

    assign scl = scl_low ? 1'b0 : 1'bz;
    assign sda = sda_low ? 1'b0 : 1'bz;

    (* ASYNC_REG = "TRUE" *)
    reg [1:0] scl_sync, sda_sync;

    always @(posedge clk) begin
        if (rst) begin
            scl_sync <= 2'b11;
            sda_sync <= 2'b11;
        end
        else begin
            scl_sync <= {scl_sync[0], scl};
            sda_sync <= {sda_sync[0], sda};
        end
    end

    // ========================================
    // I2C TIMING
    // ========================================
    // 100 MHz / 250 = 400 kHz state tick

    reg [7:0] divider;

    wire tick = (divider == 8'd249);

    always @(posedge clk) begin
        if (rst || tick)
            divider <= 0;
        else
            divider <= divider + 1'b1;
    end

    // ========================================
    // ADV7511 CONFIGURATION ROM
    // ========================================

    localparam LAST_REG = 5'd20;

    reg [4:0] reg_index;
    reg [15:0] config_word;

    always @(*) begin
        case (reg_index)

            5'd0:  config_word = 16'hD6C0;
            5'd1:  config_word = 16'h4110;

            // Required fixed registers
            5'd2:  config_word = 16'h9803;
            5'd3:  config_word = 16'h9AE0;
            5'd4:  config_word = 16'h9C30;
            5'd5:  config_word = 16'h9D61;
            5'd6:  config_word = 16'hA2A4;
            5'd7:  config_word = 16'hA3A4;
            5'd8:  config_word = 16'hE0D0;
            5'd9:  config_word = 16'hF900;

            // 16-bit YCbCr 422, separate syncs
            5'd10: config_word = 16'h1501;
            5'd11: config_word = 16'h16B9;
            5'd12: config_word = 16'h1700;

            // Disable colour space conversion
            5'd13: config_word = 16'h1846;

            // Input justification
            5'd14: config_word = 16'h4808;

            // No input clock delay
            5'd15: config_word = 16'hBA60;

            // HDMI, HDCP disabled
            5'd16: config_word = 16'hAF06;

            // AVI InfoFrame
            5'd17: config_word = 16'h5520;
            5'd18: config_word = 16'h5650;
            5'd19: config_word = 16'h4A80;
            5'd20: config_word = 16'h4410;

            default:
                config_word = 16'h0000;

        endcase
    end

    // ========================================
    // I2C MASTER STATE MACHINE
    // ========================================

    localparam S_DELAY       = 5'd0;
    localparam S_LOAD        = 5'd1;
    localparam S_START       = 5'd2;
    localparam S_START_LOW   = 5'd3;
    localparam S_BIT_SETUP   = 5'd4;
    localparam S_BIT_HIGH    = 5'd5;
    localparam S_BIT_WAIT    = 5'd6;
    localparam S_BIT_FALL    = 5'd7;
    localparam S_ACK_SETUP   = 5'd8;
    localparam S_ACK_HIGH    = 5'd9;
    localparam S_ACK_SAMPLE  = 5'd10;
    localparam S_ACK_FALL    = 5'd11;
    localparam S_STOP_LOW    = 5'd12;
    localparam S_STOP_HIGH   = 5'd13;
    localparam S_STOP_RELEASE = 5'd14;
    localparam S_NEXT        = 5'd15;
    localparam S_DONE        = 5'd16;

    reg [4:0] state;

    reg [23:0] tx_shift;
    reg [2:0] bit_index;
    reg [1:0] byte_index;

    reg [15:0] delay_count;
    reg nack;

    always @(posedge clk) begin

        if (rst) begin

            state       <= S_DELAY;
            reg_index   <= 0;
            tx_shift    <= 0;
            bit_index   <= 7;
            byte_index  <= 0;
            delay_count <= 0;

            scl_low <= 0;
            sda_low <= 0;

            nack  <= 0;
            ready <= 0;
            error <= 0;

        end

        else if (tick) begin

            case (state)

                // Allow transmitter to settle
                S_DELAY: begin

                    scl_low <= 0;
                    sda_low <= 0;

                    if (delay_count == 16'd7999) begin
                        delay_count <= 0;
                        state <= S_LOAD;
                    end
                    else
                        delay_count <= delay_count + 1'b1;

                end

                S_LOAD: begin

                    // 0x72 = 7-bit address 0x39 + W
                    tx_shift <= {
                        8'h72,
                        config_word
                    };

                    bit_index  <= 7;
                    byte_index <= 0;
                    nack       <= 0;

                    scl_low <= 0;
                    sda_low <= 0;

                    state <= S_START;

                end

                // START: SDA falls while SCL high
                S_START: begin
                    if (scl_sync[1]) begin
                        sda_low <= 1;
                        state <= S_START_LOW;
                    end
                end

                S_START_LOW: begin
                    scl_low <= 1;
                    state <= S_BIT_SETUP;
                end

                // Present data while SCL is low
                S_BIT_SETUP: begin
                    sda_low <= !tx_shift[23];
                    state <= S_BIT_HIGH;
                end

                S_BIT_HIGH: begin
                    scl_low <= 0;
                    state <= S_BIT_WAIT;
                end

                S_BIT_WAIT: begin
                    if (scl_sync[1])
                        state <= S_BIT_FALL;
                end

                S_BIT_FALL: begin

                    scl_low <= 1;

                    tx_shift <= {
                        tx_shift[22:0],
                        1'b0
                    };

                    if (bit_index == 0) begin
                        bit_index <= 7;
                        state <= S_ACK_SETUP;
                    end
                    else begin
                        bit_index <= bit_index - 1'b1;
                        state <= S_BIT_SETUP;
                    end

                end

                // Release SDA for slave ACK
                S_ACK_SETUP: begin
                    sda_low <= 0;
                    state <= S_ACK_HIGH;
                end

                S_ACK_HIGH: begin
                    scl_low <= 0;
                    state <= S_ACK_SAMPLE;
                end

                S_ACK_SAMPLE: begin

                    if (scl_sync[1]) begin
                        nack  <= sda_sync[1];
                        state <= S_ACK_FALL;
                    end

                end

                S_ACK_FALL: begin

                    scl_low <= 1;

                    if (nack ||
                        byte_index == 2)
                        state <= S_STOP_LOW;

                    else begin
                        byte_index <= byte_index + 1'b1;
                        state <= S_BIT_SETUP;
                    end

                end

                // STOP sequence
                S_STOP_LOW: begin
                    scl_low <= 1;
                    sda_low <= 1;
                    state <= S_STOP_HIGH;
                end

                S_STOP_HIGH: begin
                    scl_low <= 0;
                    state <= S_STOP_RELEASE;
                end

                S_STOP_RELEASE: begin
                    if (scl_sync[1]) begin
                        sda_low <= 0;
                        state <= S_NEXT;
                    end
                end

                S_NEXT: begin

                    if (nack) begin

                        error       <= 1;
                        ready       <= 0;
                        reg_index   <= 0;
                        delay_count <= 0;

                        state <= S_DELAY;

                    end

                    else if (reg_index == LAST_REG) begin

                        ready <= 1;
                        error <= 0;

                        state <= S_DONE;

                    end

                    else begin

                        reg_index <= reg_index + 1'b1;
                        state <= S_LOAD;

                    end

                end

                S_DONE: begin

                    scl_low <= 0;
                    sda_low <= 0;

                    ready <= 1;

                end

                default:
                    state <= S_DELAY;

            endcase

        end

    end

endmodule