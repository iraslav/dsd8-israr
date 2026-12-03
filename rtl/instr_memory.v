// prog_counter.v -- the 9-bit PC and its next-address selection
// Spec: Section 5.3, R6-R7. Port list FROZEN.
//
//   reset (synchronous, active-low) : pc <= 0x000
//   pc_en = 1, pc_load = 1          : pc <= branch_addr   (JMP / taken Bcc)
//   pc_en = 1, pc_load = 0          : pc <= pc + 1        (wraps at 9 bits)
//   pc_en = 0                       : pc holds            (stall, HLT)
//
// pc_load is ignored while pc_en is low: the control unit only asserts
// pc_en on the single "commit" cycle of each instruction, so the PC can
// never move twice for one instruction.

// prog_counter.v -- the 9-bit PC and its next-address selection
// Spec: Section 5.3, R6-R7. Port list FROZEN.
//
//   reset (synchronous, active-low) : pc <= 0x000
//   pc_en = 1, pc_load = 1          : pc <= branch_addr   (JMP / taken Bcc)
//   pc_en = 1, pc_load = 0          : pc <= pc + 1        (wraps at 9 bits)
//   pc_en = 0                       : pc holds            (stall, HLT)
//
// pc_load is ignored while pc_en is low: the control unit only asserts
// pc_en on the single "commit" cycle of each instruction, so the PC can
// never move twice for one instruction.

module prog_counter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pc_en,        // advance or load this cycle
    input  wire       pc_load,      // 1 = load branch_addr, 0 = increment
    input  wire [8:0] branch_addr,
    output reg  [8:0] pc
);

    always @(posedge clk) begin
        if (!rst_n)
            pc <= 9'h000;
        else if (pc_en)
            pc <= pc_load ? branch_addr : (pc + 9'd1);   // 9-bit add wraps by itself
    end

endmodule
