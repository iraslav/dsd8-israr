// tb_control_unit.v -- self-checking test for control_unit (Section 6, R11, R17, R19, R22)
// For every opcode (and every cond x flags combination for Bcc) it runs one
// instruction through the FSM and checks:
//   - exactly one commit cycle (pc_en, or the HLT writeback) and exactly one retire pulse,
//     arriving the cycle after the commit
//   - the commit-cycle control signals match Section 6.2's table
//   - nothing is asserted on non-commit cycles (no architectural change)
//   - IN/OUT: request held, nothing committed while io_ready = 0 (stall of N cycles)
//   - HLT: halted rises AFTER the retire pulse and never falls; nothing else retires
`timescale 1ns/1ps
module tb_control_unit;
    reg clk = 0, rst_n = 0, io_ready = 0;
    reg [3:0] opcode = 0, flags = 0;
    reg [2:0] cond = 0;
    wire pc_en, pc_load, rf_we, mem_we, io_rd, io_wr, flags_we, halted, retire;
    wire [1:0] wb_sel;
    integer errors = 0, op, c, f, cycles, commits, retires, stall, commit_cycle, retire_cycle;
    reg [6:0] seen;   // {rf_we, mem_we, flags_we, pc_load, io_rd, io_wr, pc_en} at commit
    reg [1:0] seen_wb;
    reg exp_taken;

    control_unit dut (.clk(clk), .rst_n(rst_n), .opcode(opcode), .cond(cond), .flags(flags),
        .io_ready(io_ready), .pc_en(pc_en), .pc_load(pc_load), .rf_we(rf_we), .mem_we(mem_we),
        .io_rd(io_rd), .io_wr(io_wr), .flags_we(flags_we), .wb_sel(wb_sel), .halted(halted), .retire(retire));
    always #5 clk = ~clk;

    function taken_ref; input [2:0] cc; input [3:0] fl;   // Section 3.3, written independently
        begin
            case (cc)
                0: taken_ref = fl[3] == 1; 1: taken_ref = fl[3] == 0;
                2: taken_ref = fl[1] == 1; 3: taken_ref = fl[1] == 0;
                4: taken_ref = fl[2] == 1; 5: taken_ref = fl[2] == 0;
                6: taken_ref = fl[0] == 1; default: taken_ref = fl[0] == 0;
            endcase
        end
    endfunction

    task fail(input [511:0] msg); begin
        errors = errors + 1;
        if (errors < 30) $display("  FAIL op=%h cond=%0d flags=%b: %0s", opcode, cond, flags, msg);
    end endtask

    // run one instruction from a fresh reset; io_ready rises after `stall` cycles of request
    task run_one(input [3:0] o, input [2:0] cc, input [3:0] fl, input integer stall_n);
        integer req_cycles;
        begin
            opcode = o; cond = cc; flags = fl; io_ready = 0;
            rst_n = 0; @(posedge clk); @(posedge clk); #1 rst_n = 1;
            commits = 0; retires = 0; cycles = 0; seen = 0; seen_wb = 0; req_cycles = 0;
            commit_cycle = -1; retire_cycle = -1;
            while (cycles < 40 && !(retires > 0 && cycles > retire_cycle + 1)) begin
                // drive io_ready like a peripheral: only while a request is active (R20)
                io_ready = (io_rd || io_wr) && (req_cycles >= stall_n);
                #1;
                if (retire) begin retires = retires + 1; retire_cycle = cycles; end
                if (pc_en || (o == 4'hF && dut.state == 3'd4)) begin
                    commits = commits + 1; commit_cycle = cycles;
                    seen = {rf_we, mem_we, flags_we, pc_load, io_rd, io_wr, pc_en}; seen_wb = wb_sel;
                end else if (rf_we || mem_we || flags_we || pc_load) begin
                    fail("write enable asserted outside the commit cycle");
                end
                if ((io_rd || io_wr) && !io_ready && (pc_en || rf_we)) fail("committed while io_ready=0");
                if (io_rd || io_wr) req_cycles = req_cycles + 1;
                @(posedge clk); #1; cycles = cycles + 1;
                if (o != 4'hE && (io_rd || io_wr)) fail("I/O request for a non-I/O opcode");
            end
            io_ready = 0;
            if (commits != 1) fail("expected exactly one commit cycle");
            if (retires != 1) fail("expected exactly one retire pulse");
            if (retire_cycle != commit_cycle + 1) fail("retire must pulse the cycle after commit");
            if (o == 4'hE && req_cycles < stall_n + 1) fail("request not held through the stall");
        end
    endtask

    initial begin
        for (op = 0; op < 16; op = op + 1) begin
            if (op == 4'hD) begin
                for (c = 0; c < 8; c = c + 1)
                    for (f = 0; f < 16; f = f + 1) begin
                        run_one(op, c, f, 0);
                        exp_taken = taken_ref(c, f);
                        if (seen !== {1'b0, 1'b0, 1'b0, exp_taken, 1'b0, 1'b0, 1'b1}) fail("Bcc control word / R17");
                    end
            end else if (op == 4'hE) begin
                for (stall = 0; stall < 6; stall = stall + 1) begin
                    run_one(op, 0, 4'b1010, stall);
                    // rf_we raised for both IN and OUT; dsd8_cpu masks it for OUT using io_dir
                    if (seen !== 7'b1000111 || seen_wb !== 2'd3) fail("IN/OUT control word");
                end
            end else if (op == 4'hF) begin
                run_one(op, 0, 4'b0000, 0);
                if (seen !== 7'b0000000) fail("HLT must change nothing");
                if (!halted) fail("halted not asserted");
                repeat (20) begin @(posedge clk); #1; if (retire || !halted || pc_en) fail("activity after HLT"); end
            end else begin
                run_one(op, 0, 4'b0101, 0);
                case (op)
                    0:  if (seen !== 7'b0000001) fail("NOP control word");
                    1:  if (seen !== 7'b1000001 || seen_wb !== 2) fail("LDI control word");
                    2:  if (seen !== 7'b1000001 || seen_wb !== 1) fail("LD control word");
                    3:  if (seen !== 7'b0100001) fail("ST control word");
                    4,5,6,7,8,9,10: if (seen !== 7'b1010001 || seen_wb !== 0) fail("ALU control word");
                    11: if (seen !== 7'b0010001) fail("CMP control word (must NOT write a register)");
                    12: if (seen !== 7'b0001001) fail("JMP control word");
                    default: ;
                endcase
            end
        end
        // halted must hold until reset, and reset must clear it
        rst_n = 0; @(posedge clk); #1; if (halted) fail("reset did not clear halted");
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
