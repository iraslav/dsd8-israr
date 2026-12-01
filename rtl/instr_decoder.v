// instr_decoder.v -- splits the instruction word into fields
// Owner: member A -- this is YOUR module; you are individually examined
// on it at the oral defence.
// Spec: Section 5.5. Purely combinational. Port list is FROZEN.
//
// Section 5.5's note on deliberate field overlaps applies here: rd and
// cond are the same bits; imm8 and port are the same bits; rs1 and the
// top of addr9 overlap. Extract all of them unconditionally from the
// bit positions given in Appendix A -- the control unit is what
// chooses which ones are meaningful, based on opcode. This module
// should never look at opcode to decide what to output.
//
// The body below is an unimplemented placeholder (every output tied to
// zero, so this compiles and lints clean with no inferred latches).
// Replace each assign with the correct bit slice.
module instr_decoder (
    input wire [15:0] instruction,
    output wire [3:0] opcode,
    output wire [2:0] rd,
    output wire [2:0] rs1,
    output wire [2:0] rs2,
    output wire [7:0] immediate,
    output wire [8:0] address,
    output wire [2:0] condition,
    output wire direction,
    output wire [7:0] port
);
    assign opcode = instruction[15:12];
    assign rd = instruction[11:9];
    assign rs1 = instruction[8:6];
    assign rs2 = instruction[5:3];
    assign immediate = instruction[7:0];  // constant (LDI
    assign address = instruction[8:0];   // jump target
    assign condition = instruction[11:9]; // branch condition
    assign direction = instruction[8];  // 0 = IN, 1 = OUT
    assign port = instruction[7:0];// port number
endmodule
