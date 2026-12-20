module rv32_core #(
    parameter INIT_FILE = "firmware.hex",
    parameter ENABLE_MMIO = 1
)(
    input  wire        clk,
    input  wire        rst,

    // External memory/peripheral bus
    output wire        bus_en,
    output wire [3:0]  bus_we,
    output wire [31:0] bus_addr,
    output wire [31:0] bus_wdata,
    input  wire [31:0] bus_rdata,

    // Fault interface
    output reg         halted,
    output reg  [31:0] fault_pc,

    // Retirement interface
    output wire        retire_valid,
    output wire [31:0] retire_pc,
    output wire        retire_we,
    output wire [4:0]  retire_rd,
    output wire [31:0] retire_data,

    // Performance counters
    output reg [31:0] cycle_count,
    output reg [31:0] instr_count,
    output reg [31:0] stall_count,
    output reg [31:0] redirect_count,
    output reg [31:0] forward_count
);

    // ========================================
    // IF STAGE
    // ========================================

    wire [31:0] pc;
    wire [31:0] id_instr;

    wire stall_pc;
    wire stall_if_id;
    wire flush_if_id;
    wire flush_id_ex;
    wire load_use_stall;

    wire ex_redirect;
    wire ex_fault;
    wire ex_kill;
    wire [31:0] ex_target;

    wire fetch_addr_ok =
        (pc < 32'h00004000) &&
        (pc[1:0] == 2'b00);

    wire fetch_en =
        !rst && !halted && !stall_pc &&
        !flush_if_id && fetch_addr_ok;

    pc_reg u_pc (
        .clk(clk),
        .rst(rst),
        .stall(stall_pc || halted || ex_fault),
        .redirect(ex_redirect),
        .target(ex_target),
        .pc(pc)
    );

    instruction_bram #(
        .ADDR_WIDTH(12),
        .INIT_FILE(INIT_FILE)
    ) u_imem (
        .clk(clk),
        .en(fetch_en),
        .addr(pc),
        .instr(id_instr)
    );

    // ========================================
    // IF/ID BOUNDARY
    // ========================================

    wire        id_valid;
    wire [31:0] id_pc;

    if_id_reg u_if_id (
        .clk(clk),
        .rst(rst),
        .stall(stall_if_id),
        .flush(flush_if_id),
        .if_valid(!halted),
        .if_pc(pc),
        .id_valid(id_valid),
        .id_pc(id_pc)
    );

    // ========================================
    // ID STAGE
    // ========================================

    wire [6:0] id_opcode = id_instr[6:0];
    wire [4:0] id_rd     = id_instr[11:7];
    wire [2:0] id_funct3 = id_instr[14:12];
    wire [4:0] id_rs1    = id_instr[19:15];
    wire [4:0] id_rs2    = id_instr[24:20];
    wire [6:0] id_funct7 = id_instr[31:25];

    wire [31:0] id_rs1_data;
    wire [31:0] id_rs2_data;
    wire [31:0] id_imm;

    wire [3:0] id_alu_op;
    wire [1:0] id_alu_src_a;
    wire       id_alu_src_b;
    wire [1:0] id_wb_sel;

    wire id_reg_write;
    wire id_mem_read;
    wire id_mem_write;
    wire id_branch;
    wire id_jal;
    wire id_jalr;
    wire id_uses_rs1;
    wire id_uses_rs2;
    wire id_alu_illegal;
    wire id_decode_illegal;

    wire id_illegal =
        id_decode_illegal ||
        (id_pc >= 32'h00004000) ||
        (id_pc[1:0] != 2'b00);

    // WB feedback
    wire        wb_we;
    wire [4:0]  wb_rd;
    wire [31:0] wb_data;

    regfile u_regfile (
        .clk(clk),
        .rst(rst),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd1(id_rs1_data),
        .rd2(id_rs2_data),
        .we(wb_we),
        .rd(wb_rd),
        .wd(wb_data)
    );

    imm_gen u_imm (
        .instr(id_instr),
        .imm(id_imm)
    );

    alu_decoder u_alu_decode (
        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7),
        .alu_op(id_alu_op),
        .illegal(id_alu_illegal)
    );

    control_unit u_control (
        .opcode(id_opcode),
        .funct3(id_funct3),
        .alu_illegal(id_alu_illegal),

        .reg_write(id_reg_write),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),

        .alu_src_a(id_alu_src_a),
        .alu_src_b(id_alu_src_b),
        .wb_sel(id_wb_sel),

        .branch(id_branch),
        .jal(id_jal),
        .jalr(id_jalr),

        .uses_rs1(id_uses_rs1),
        .uses_rs2(id_uses_rs2),
        .illegal(id_decode_illegal)
    );

    // ========================================
    // ID/EX REGISTER
    // ========================================

    wire        ex_valid;
    wire [31:0] ex_pc;
    wire [31:0] ex_rs1_data;
    wire [31:0] ex_rs2_data;
    wire [31:0] ex_imm;

    wire [4:0] ex_rs1;
    wire [4:0] ex_rs2;
    wire [4:0] ex_rd;
    wire [2:0] ex_funct3;

    wire [3:0] ex_alu_op;
    wire [1:0] ex_alu_src_a;
    wire       ex_alu_src_b;
    wire [1:0] ex_wb_sel;

    wire ex_reg_write;
    wire ex_mem_read;
    wire ex_mem_write;
    wire ex_branch;
    wire ex_jal;
    wire ex_jalr;
    wire ex_uses_rs1;
    wire ex_uses_rs2;
    wire ex_illegal;

    id_ex_reg u_id_ex (
        .clk(clk),
        .rst(rst),
        .flush(flush_id_ex),

        .id_valid(id_valid),
        .id_pc(id_pc),
        .id_rs1_data(id_rs1_data),
        .id_rs2_data(id_rs2_data),
        .id_imm(id_imm),

        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_rd(id_rd),
        .id_funct3(id_funct3),

        .id_alu_op(id_alu_op),
        .id_alu_src_a(id_alu_src_a),
        .id_alu_src_b(id_alu_src_b),
        .id_wb_sel(id_wb_sel),

        .id_reg_write(id_reg_write),
        .id_mem_read(id_mem_read),
        .id_mem_write(id_mem_write),

        .id_branch(id_branch),
        .id_jal(id_jal),
        .id_jalr(id_jalr),

        .id_uses_rs1(id_uses_rs1),
        .id_uses_rs2(id_uses_rs2),
        .id_illegal(id_illegal),

        .ex_valid(ex_valid),
        .ex_pc(ex_pc),
        .ex_rs1_data(ex_rs1_data),
        .ex_rs2_data(ex_rs2_data),
        .ex_imm(ex_imm),

        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),

        .ex_alu_op(ex_alu_op),
        .ex_alu_src_a(ex_alu_src_a),
        .ex_alu_src_b(ex_alu_src_b),
        .ex_wb_sel(ex_wb_sel),

        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),

        .ex_branch(ex_branch),
        .ex_jal(ex_jal),
        .ex_jalr(ex_jalr),

        .ex_uses_rs1(ex_uses_rs1),
        .ex_uses_rs2(ex_uses_rs2),
        .ex_illegal(ex_illegal)
    );

    // ========================================
    // MEM AND WB FORWARDING SIGNALS
    // ========================================

    wire        mem_valid;
    wire        mem_reg_write;
    wire        mem_mem_read;
    wire [4:0]  mem_rd;
    wire [31:0] mem_forward_value;

    wire        wb_valid;
    wire        wb_reg_write;
    wire        wb_mem_read;
    wire [31:0] wb_forward_value;

    // ========================================
    // HAZARD DETECTION
    // ========================================

    hazard_unit u_hazard (
        .id_valid(id_valid),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_uses_rs1(id_uses_rs1),
        .id_uses_rs2(id_uses_rs2),

        .ex_valid(ex_valid),
        .ex_mem_read(ex_mem_read),
        .ex_rd(ex_rd),

        .ex_redirect(ex_kill),

        .stall_pc(stall_pc),
        .stall_if_id(stall_if_id),
        .flush_if_id(flush_if_id),
        .flush_id_ex(flush_id_ex),

        .mem_valid(mem_valid),
        .mem_mem_read(mem_mem_read),
        .mem_rd(mem_rd),

        .load_use_stall(load_use_stall)
    );

    // ========================================
    // ID STAGE - LOOKAHEAD FORWARDING SELECT
    // ========================================

    wire [1:0] id_forward_a;
    wire [1:0] id_forward_b;

    forwarding_unit u_forward (
        .ex_valid(id_valid),
        .ex_rs1(id_rs1),
        .ex_rs2(id_rs2),
        .ex_uses_rs1(id_uses_rs1),
        .ex_uses_rs2(id_uses_rs2),

        .mem_valid(ex_valid),
        .mem_reg_write(ex_reg_write),
        .mem_read(ex_mem_read),
        .mem_rd(ex_rd),

        .wb_valid(mem_valid),
        .wb_reg_write(mem_reg_write && !mem_mem_read),
        .wb_rd(mem_rd),

        .forward_a(id_forward_a),
        .forward_b(id_forward_b)
    );

    // Registered forwarding selectors
    reg [1:0] forward_a;
    reg [1:0] forward_b;

    always @(posedge clk) begin
        if (rst || flush_id_ex) begin
            forward_a <= 2'b00;
            forward_b <= 2'b00;
        end
        else begin
            forward_a <= id_forward_a;
            forward_b <= id_forward_b;
        end
    end

    // ========================================
    // EX STAGE - REGISTERED FORWARDING
    // ========================================

    wire [31:0] forwarded_rs1 =
        (forward_a == 2'b10) ? mem_forward_value :
        (forward_a == 2'b01) ? wb_forward_value :
                              ex_rs1_data;

    wire [31:0] forwarded_rs2 =
        (forward_b == 2'b10) ? mem_forward_value :
        (forward_b == 2'b01) ? wb_forward_value :
                              ex_rs2_data;

    // ========================================
    // EX STAGE - ALU
    // ========================================

    wire [31:0] alu_a =
        (ex_alu_src_a == 2'b01) ? ex_pc :
        (ex_alu_src_a == 2'b10) ? 32'b0 :
                                 forwarded_rs1;

    wire [31:0] alu_b =
        ex_alu_src_b ? ex_imm : forwarded_rs2;

    wire [31:0] ex_alu_result;

    alu u_alu (
        .a(alu_a),
        .b(alu_b),
        .alu_op(ex_alu_op),
        .result(ex_alu_result)
    );

    wire [31:0] ex_forward_value =
        (ex_wb_sel == 2'b10) ?
        ex_pc + 32'd4 : ex_alu_result;

    // ========================================
    // EX STAGE - ADDRESS GENERATION UNIT
    // ========================================

    // PC-relative addressing for branches and JAL.
    // Register-relative addressing for JALR,
    // loads and stores.

    wire [31:0] address_base =
        (ex_branch || ex_jal) ? ex_pc : forwarded_rs1;

    wire [31:0] ex_address =
        address_base + ex_imm;

    // ========================================
    // EX STAGE - BRANCH RESOLUTION
    // ========================================

    wire ex_taken;
    wire ex_branch_misaligned;

    branch_unit u_branch (
        .valid(ex_valid),
        .branch(ex_branch),
        .jal(ex_jal),
        .jalr(ex_jalr),

        .funct3(ex_funct3),
        .rs1_data(forwarded_rs1),
        .rs2_data(forwarded_rs2),
        .alu_result(ex_address),

        .taken(ex_taken),
        .target(ex_target),
        .misaligned(ex_branch_misaligned)
    );

    // ========================================
    // EX STAGE - STORE ALIGNMENT
    // ========================================

    wire [3:0]  ex_byte_en;
    wire [31:0] ex_store_data;
    wire        ex_mem_misaligned;

    load_store_unit u_store_align (
        .mem_read(ex_mem_read && ex_valid),
        .mem_write(ex_mem_write && ex_valid),
        .funct3(ex_funct3),
        .addr_offset(ex_address[1:0]),

        .store_data(forwarded_rs2),
        .mem_data(32'b0),

        .byte_en(ex_byte_en),
        .aligned_wdata(ex_store_data),
        .load_data(),
        .misaligned(ex_mem_misaligned)
    );

    // ========================================
    // EX STAGE - ACCESS VALIDATION
    // ========================================

    wire dmem_address_ok =
        (ex_address >= 32'h10000000) &&
        (ex_address <  32'h10004000);

    wire mmio_address_ok = ENABLE_MMIO &&
        (
            ((ex_address >= 32'h40000000) &&
             (ex_address <  32'h40000200)) ||

            ((ex_address >= 32'h40001000) &&
             (ex_address <  32'h40002100))
        );

    wire invalid_mem_access =
        (ex_mem_read || ex_mem_write) &&
        !(dmem_address_ok || mmio_address_ok);

    assign ex_fault = ex_valid && (
        ex_illegal ||
        ex_branch_misaligned ||
        ex_mem_misaligned ||
        invalid_mem_access
    );

    assign ex_redirect =
        ex_taken && !ex_fault;

    assign ex_kill =
        ex_redirect || ex_fault;

    // ========================================
    // STICKY FAULT STATUS
    // ========================================

    always @(posedge clk) begin
        if (rst) begin
            halted   <= 1'b0;
            fault_pc <= 32'b0;
        end
        else if (ex_fault) begin
            halted   <= 1'b1;
            fault_pc <= ex_pc;
        end
    end

    // ========================================
    // EX/MEM REGISTER
    // ========================================

    wire [31:0] mem_pc;
    wire [31:0] mem_alu_result;
    wire [31:0] mem_store_data;
    wire [3:0]  mem_byte_en;

    wire [2:0] mem_funct3;
    wire [1:0] mem_wb_sel;
    wire       mem_mem_write;

    ex_mem_reg u_ex_mem (
        .clk(clk),
        .rst(rst),

        .ex_valid(ex_valid && !ex_fault),
        .ex_pc(ex_pc),
        .ex_alu_result(ex_alu_result),
        .ex_forward_value(ex_forward_value),
        .ex_store_data(ex_store_data),
        .ex_byte_en(ex_byte_en),

        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),
        .ex_wb_sel(ex_wb_sel),

        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),

        .mem_valid(mem_valid),
        .mem_pc(mem_pc),
        .mem_alu_result(mem_alu_result),
        .mem_forward_value(mem_forward_value),
        .mem_store_data(mem_store_data),
        .mem_byte_en(mem_byte_en),

        .mem_rd(mem_rd),
        .mem_funct3(mem_funct3),
        .mem_wb_sel(mem_wb_sel),

        .mem_reg_write(mem_reg_write),
        .mem_mem_read(mem_mem_read),
        .mem_mem_write(mem_mem_write)
    );

    // ========================================
    // MEM STAGE - EXTERNAL BUS
    // ========================================

    assign bus_en =
        !rst && mem_valid &&
        (mem_mem_read || mem_mem_write);

    assign bus_we =
        (bus_en && mem_mem_write) ?
        mem_byte_en : 4'b0000;

    assign bus_addr  = mem_alu_result;
    assign bus_wdata = mem_store_data;

    // ========================================
    // MEM/WB REGISTER
    // ========================================

    wire [31:0] wb_pc;
    wire [1:0]  wb_addr_offset;
    wire [2:0]  wb_funct3;
    wire [1:0]  wb_wb_sel;

    mem_wb_reg u_mem_wb (
        .clk(clk),
        .rst(rst),

        .mem_valid(mem_valid),
        .mem_pc(mem_pc),
        .mem_forward_value(mem_forward_value),

        .mem_addr_offset(mem_alu_result[1:0]),
        .mem_funct3(mem_funct3),
        .mem_rd(mem_rd),
        .mem_wb_sel(mem_wb_sel),

        .mem_reg_write(mem_reg_write),
        .mem_mem_read(mem_mem_read),

        .wb_valid(wb_valid),
        .wb_pc(wb_pc),
        .wb_forward_value(wb_forward_value),

        .wb_addr_offset(wb_addr_offset),
        .wb_funct3(wb_funct3),
        .wb_rd(wb_rd),
        .wb_wb_sel(wb_wb_sel),

        .wb_reg_write(wb_reg_write),
        .wb_mem_read(wb_mem_read)
    );

    // ========================================
    // WB STAGE
    // ========================================

    wire [31:0] wb_load_data;

    load_store_unit u_load_extract (
        .mem_read(wb_valid && wb_mem_read),
        .mem_write(1'b0),
        .funct3(wb_funct3),
        .addr_offset(wb_addr_offset),

        .store_data(32'b0),
        .mem_data(bus_rdata),

        .byte_en(),
        .aligned_wdata(),
        .load_data(wb_load_data),
        .misaligned()
    );

    assign wb_data =
        (wb_wb_sel == 2'b01) ?
        wb_load_data : wb_forward_value;

    assign wb_we =
        !rst && wb_valid &&
        wb_reg_write && (wb_rd != 5'b0);

    // ========================================
    // RETIREMENT INTERFACE
    // ========================================

    assign retire_valid = wb_valid && !rst;
    assign retire_pc    = wb_pc;
    assign retire_we    = wb_we;
    assign retire_rd    = wb_rd;
    assign retire_data  = wb_data;

    // ========================================
    // PERFORMANCE MONITORING
    // ========================================

    always @(posedge clk) begin
        if (rst) begin
            cycle_count    <= 32'b0;
            instr_count    <= 32'b0;
            stall_count    <= 32'b0;
            redirect_count <= 32'b0;
            forward_count  <= 32'b0;
        end
        else begin
            if (!halted || mem_valid || wb_valid)
                cycle_count <= cycle_count + 1;

            if (wb_valid)
                instr_count <= instr_count + 1;

            if (load_use_stall)
                stall_count <= stall_count + 1;

            if (ex_redirect)
                redirect_count <= redirect_count + 1;

            if (ex_valid && !ex_fault)
                forward_count <= forward_count +
                    {31'b0, (forward_a != 2'b00)} +
                    {31'b0, (forward_b != 2'b00)};
        end
    end

endmodule