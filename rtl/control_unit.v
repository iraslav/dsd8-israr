// control_unit.v -- the multi-cycle FSM that sequences every instruction
// Spec: Section 6 (recommended FSM + control-signal table), R11, R13,
// R17, R19, R22. Port list FROZEN.
//
// ---------------------------------------------------------------------
// Microarchitecture (docs/ARCHITECTURE.md has the full description)
// ---------------------------------------------------------------------
// Multi-cycle FSM, the structure Section 6.1 recommends:
//
//     FETCH -> DECODE -> EXECUTE -+-> WRITEBACK ---------------> FETCH
//                                 |      ^      (ALU, LDI, CMP, JMP, Bcc, NOP)
//                                 |      |
//                                 +-> MEMIO --+ LD : MEMIO -> WRITEBACK
//                                 |           + ST : MEMIO (commit)  -> FETCH
//                                 |           + IN/OUT: MEMIO waits while
//                                 |             io_ready=0, commits on the
//                                 |             edge where io_ready=1 -> FETCH
//                                 +-> WRITEBACK (HLT) -> HALTED (forever)
//
// There is NO separate physical instruction register: the PC is held
// constant until the commit edge, so instr_memory's combinational output
// (imem_data) stays stable for the whole instruction and plays that role.
// FETCH / DECODE / EXECUTE therefore change no architectural state; they
// are the cycles in which the instruction word, the decoded fields /
// register operands, and the ALU result respectively become valid.
//
// "Commit" = the single clock edge at which an instruction's
// architectural effects (register, flags, memory, PC) take place:
//     WRITEBACK                 for NOP LDI LD ALU-ops CMP JMP Bcc HLT
//     MEMIO                     for ST
//     MEMIO with io_ready = 1   for IN / OUT
// retire is a registered copy of commit, so it pulses for exactly one
// cycle, in the cycle AFTER the commit edge, when every retire_* output
// in dsd8_cpu (and the flag register) already holds the finished values.
// halted rises one cycle after the HLT retire pulse, so the harness
// always records the HLT trace line before it stops.
//
// The IN/OUT problem: both are opcode 0xE and the frozen port list gives
// this module no io_dir input. In MEMIO for opcode 0xE this module
// therefore raises BOTH io_rd and io_wr (and rf_we on the ready edge);
// dsd8_cpu qualifies them with instr[8] (io_dir) so IN only reads and
// writes a register, and OUT only writes the port. See docs D5.
//
// All datapath control outputs come from one combinational always block
// that assigns every output a default first (no inferred latches).
// state, retire and halted are flip-flops.

module control_unit (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [3:0] opcode,
    input  wire [2:0] cond,
    input  wire [3:0] flags,      // {Z,N,C,V}
    input  wire       io_ready,
    output reg        pc_en,
    output reg        pc_load,
    output reg        rf_we,
    output reg        mem_we,
    output reg        io_rd,
    output reg        io_wr,
    output reg        flags_we,
    output reg  [1:0] wb_sel,     // 0=ALU 1=DMEM 2=imm8 3=io_rdata
    output reg        halted,
    output reg        retire
);

    // ---- state encoding (visible in the VCD as control_unit.state) ----
    localparam [2:0] S_FETCH     = 3'd0,
                     S_DECODE    = 3'd1,
                     S_EXECUTE   = 3'd2,
                     S_MEMIO     = 3'd3,
                     S_WRITEBACK = 3'd4,
                     S_HALTED    = 3'd5;

    // ---- opcodes ----
    localparam [3:0] OP_NOP = 4'h0, OP_LDI = 4'h1, OP_LD  = 4'h2, OP_ST  = 4'h3,
                     OP_ADD = 4'h4, OP_SHR = 4'hA, OP_CMP = 4'hB, OP_JMP = 4'hC,
                     OP_BCC = 4'hD, OP_IO  = 4'hE, OP_HLT = 4'hF;

    localparam [1:0] WB_ALU = 2'd0, WB_DMEM = 2'd1, WB_IMM = 2'd2, WB_IO = 2'd3;

    reg [2:0] state;
    reg [2:0] next_state;
    reg       commit;            // this cycle ends with an instruction completing

    // ---- branch decision (R17): exactly the table of Section 3.3 ----
    wire flag_z = flags[3];
    wire flag_n = flags[2];
    wire flag_c = flags[1];
    wire flag_v = flags[0];
    reg  branch_taken;
    always @(*) begin
        case (cond)
            3'b000: branch_taken =  flag_z;   // BEQ
            3'b001: branch_taken = ~flag_z;   // BNE
            3'b010: branch_taken =  flag_c;   // BCS
            3'b011: branch_taken = ~flag_c;   // BCC
            3'b100: branch_taken =  flag_n;   // BMI
            3'b101: branch_taken = ~flag_n;   // BPL
            3'b110: branch_taken =  flag_v;   // BVS
            default: branch_taken = ~flag_v;  // BVC (3'b111)
        endcase
    end

    wire is_alu_wb = (opcode >= OP_ADD) && (opcode <= OP_SHR);   // ADD..SHR write a register
    wire needs_mem = (opcode == OP_LD) || (opcode == OP_ST) || (opcode == OP_IO);

    // writeback-mux selection is a pure function of the opcode (Section 6.2)
    reg [1:0] wb_sel_op;
    always @(*) begin
        case (opcode)
            OP_LDI:  wb_sel_op = WB_IMM;
            OP_LD:   wb_sel_op = WB_DMEM;
            OP_IO:   wb_sel_op = WB_IO;
            default: wb_sel_op = WB_ALU;
        endcase
    end

    // ---- next state + datapath control (combinational, defaults first) ----
    always @(*) begin
        next_state = state;
        pc_en      = 1'b0;
        pc_load    = 1'b0;
        rf_we      = 1'b0;
        mem_we     = 1'b0;
        io_rd      = 1'b0;
        io_wr      = 1'b0;
        flags_we   = 1'b0;
        wb_sel     = WB_ALU;
        commit     = 1'b0;

        case (state)
            S_FETCH: begin
                // PC addresses instruction memory; imem_data becomes valid.
                next_state = S_DECODE;
            end

            S_DECODE: begin
                // decoder fields and register-file read ports settle.
                wb_sel     = wb_sel_op;
                next_state = S_EXECUTE;
            end

            S_EXECUTE: begin
                // ALU result / branch decision / memory address are valid.
                wb_sel     = wb_sel_op;
                next_state = needs_mem ? S_MEMIO : S_WRITEBACK;
            end

            S_MEMIO: begin
                wb_sel = wb_sel_op;
                case (opcode)
                    OP_LD: begin
                        // DMEM read (combinational) -- data is written back next cycle
                        next_state = S_WRITEBACK;
                    end
                    OP_ST: begin
                        // ST has no writeback: memory write + PC advance commit here
                        mem_we     = 1'b1;
                        pc_en      = 1'b1;
                        commit     = 1'b1;
                        next_state = S_FETCH;
                    end
                    default: begin  // OP_IO: IN or OUT, honour the io_ready handshake
                        io_rd = 1'b1;   // qualified with io_dir in dsd8_cpu
                        io_wr = 1'b1;   // qualified with io_dir in dsd8_cpu
                        if (io_ready) begin
                            rf_we      = 1'b1;   // masked off for OUT in dsd8_cpu
                            pc_en      = 1'b1;
                            commit     = 1'b1;
                            next_state = S_FETCH;
                        end
                        // else: stall -- request held, no state changes (R11, R19)
                    end
                endcase
            end

            S_WRITEBACK: begin
                wb_sel = wb_sel_op;
                commit = 1'b1;
                if (opcode == OP_HLT) begin
                    // HLT: nothing written, PC holds its own address (R8)
                    next_state = S_HALTED;
                end else begin
                    pc_en      = 1'b1;
                    next_state = S_FETCH;
                    case (opcode)
                        OP_NOP: ;
                        OP_LDI, OP_LD: rf_we = 1'b1;
                        OP_CMP: flags_we = 1'b1;               // flags only, no register
                        OP_JMP: pc_load  = 1'b1;
                        OP_BCC: pc_load  = branch_taken;       // R17: only when taken
                        default: begin
                            if (is_alu_wb) begin               // ADD SUB AND OR XOR SHL SHR
                                rf_we    = 1'b1;
                                flags_we = 1'b1;
                            end
                        end
                    endcase
                end
            end

            S_HALTED: begin
                next_state = S_HALTED;   // R8/R9: nothing changes until reset
            end

            default: next_state = S_FETCH;
        endcase
    end

    // ---- state register, retire pulse, halted flag ----
    always @(posedge clk) begin
        if (!rst_n) begin
            state  <= S_FETCH;
            retire <= 1'b0;
            halted <= 1'b0;
        end else begin
            state  <= next_state;
            retire <= commit;                        // one pulse per instruction (R22)
            halted <= halted | (state == S_HALTED);  // rises one cycle after HLT retires
        end
    end

endmodule
