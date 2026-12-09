// instr_decoder.v -- splits the instruction word into fields
// Spec: Section 5.5 and Appendix A. Purely combinational. Port list FROZEN.
//
// Every field is extracted unconditionally; overlaps are deliberate
// (rd == cond, imm8 == port, rs1 overlaps addr9). The control unit and
// dsd8_cpu decide which fields are meaningful for a given opcode.

module instr_decoder (
    input  wire [15:0] instr,
    output wire [3:0]  opcode,   // instr[15:12]
    output wire [2:0]  rd,       // instr[11:9]
    output wire [2:0]  rs1,      // instr[8:6]
    output wire [2:0]  rs2,      // instr[5:3]
    output wire [7:0]  imm8,     // instr[7:0]
    output wire [8:0]  addr9,    // instr[8:0]
    output wire [2:0]  cond,     // instr[11:9]
    output wire [7:0]  port,     // instr[7:0]
    output wire        io_dir    // instr[8]: 0 = IN, 1 = OUT
);

    assign opcode = instr[15:12];
    assign rd     = instr[11:9];
    assign rs1    = instr[8:6];
    assign rs2    = instr[5:3];
    assign imm8   = instr[7:0];
    assign addr9  = instr[8:0];
    assign cond   = instr[11:9];
    assign port   = instr[7:0];
    assign io_dir = instr[8];

    // verilator lint_off UNUSEDSIGNAL
    wire [2:0] unused_rsvd = instr[2:0];
    // verilator lint_on UNUSEDSIGNAL

endmodule
