module hazard_unit (
    input  wire       id_valid,
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       id_uses_rs1,
    input  wire       id_uses_rs2,

    input  wire       ex_valid,
    input  wire       ex_mem_read,
    input  wire [4:0] ex_rd,

    input  wire       mem_valid,
    input  wire       mem_mem_read,
    input  wire [4:0] mem_rd,

    input  wire       ex_redirect,

    output wire       stall_pc,
    output wire       stall_if_id,
    output wire       flush_if_id,
    output wire       flush_id_ex,

    output wire       load_use_stall
);

    wire ex_dependency =
        (id_uses_rs1 && id_rs1 == ex_rd) ||
        (id_uses_rs2 && id_rs2 == ex_rd);

    wire mem_dependency =
        (id_uses_rs1 && id_rs1 == mem_rd) ||
        (id_uses_rs2 && id_rs2 == mem_rd);

    wire ex_hazard =
        id_valid && ex_valid &&
        ex_mem_read && (ex_rd != 0) &&
        ex_dependency;

    wire mem_hazard =
        id_valid && mem_valid &&
        mem_mem_read && (mem_rd != 0) &&
        mem_dependency;

    assign load_use_stall =
        (ex_hazard || mem_hazard) && !ex_redirect;

    assign stall_pc    = load_use_stall;
    assign stall_if_id = load_use_stall;

    assign flush_if_id = ex_redirect;
    assign flush_id_ex = ex_redirect || load_use_stall;

endmodule