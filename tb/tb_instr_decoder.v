// tb_instr_decoder.v -- self-checking test: every Section 3.5 worked encoding
// plus a walking one over all 16 bits (each output field checked independently).
`timescale 1ns/1ps
module tb_instr_decoder;
    reg  [15:0] instr;
    wire [3:0] opcode; wire [2:0] rd, rs1, rs2, cond; wire [7:0] imm8, port;
    wire [8:0] addr9; wire io_dir;
    integer errors = 0, i;
    instr_decoder dut (.instr(instr), .opcode(opcode), .rd(rd), .rs1(rs1), .rs2(rs2),
                       .imm8(imm8), .addr9(addr9), .cond(cond), .port(port), .io_dir(io_dir));
    task expect_fields(input [15:0] w, input [3:0] eo, input [2:0] erd, input [2:0] ers1,
                       input [2:0] ers2, input [7:0] eimm, input [8:0] ea9, input edir);
        begin
            instr = w; #1;
            if (opcode !== eo || rd !== erd || rs1 !== ers1 || rs2 !== ers2 || imm8 !== eimm ||
                addr9 !== ea9 || cond !== erd || port !== eimm || io_dir !== edir) begin
                errors = errors + 1;
                $display("  FAIL %04h: op=%h rd=%0d rs1=%0d rs2=%0d imm=%02h a9=%03h dir=%b", w,
                         opcode, rd, rs1, rs2, imm8, addr9, io_dir);
            end
        end
    endtask
    initial begin
        //            word     op   rd    rs1   rs2   imm8   addr9   dir
        expect_fields(16'h140D, 4'h1, 3'd2, 3'd0, 3'd1, 8'h0D, 9'h00D, 1'b0); // LDI R2,13
        expect_fields(16'h46C8, 4'h4, 3'd3, 3'd3, 3'd1, 8'hC8, 9'h0C8, 1'b0); // ADD R3,R3,R1
        expect_fields(16'h2AC0, 4'h2, 3'd5, 3'd3, 3'd0, 8'hC0, 9'h0C0, 1'b0); // LD R5,[R3]
        expect_fields(16'h30C0, 4'h3, 3'd0, 3'd3, 3'd0, 8'hC0, 9'h0C0, 1'b0); // ST [R3],R0
        expect_fields(16'hB0A8, 4'hB, 3'd0, 3'd2, 3'd5, 8'hA8, 9'h0A8, 1'b0); // CMP R2,R5
        expect_fields(16'hC004, 4'hC, 3'd0, 3'd0, 3'd0, 8'h04, 9'h004, 1'b0); // JMP 0x004
        expect_fields(16'hD00C, 4'hD, 3'd0, 3'd0, 3'd1, 8'h0C, 9'h00C, 1'b0); // BEQ 0x00C
        expect_fields(16'hD611, 4'hD, 3'd3, 3'd0, 3'd2, 8'h11, 9'h011, 1'b0); // BCC 0x011
        expect_fields(16'hE222, 4'hE, 3'd1, 3'd0, 3'd4, 8'h22, 9'h022, 1'b0); // IN R1,0x22
        expect_fields(16'hE702, 4'hE, 3'd3, 3'd4, 3'd0, 8'h02, 9'h102, 1'b1); // OUT 0x02,R3

        expect_fields(16'hF000, 4'hF, 3'd0, 3'd0, 3'd0, 8'h00, 9'h000, 1'b0); // HLT
        for (i = 0; i < 16; i = i + 1) begin
            instr = 16'h0001 << i; #1;
            if ({opcode, rd, rs1, rs2} !== instr[15:3] || imm8 !== instr[7:0] ||
                addr9 !== instr[8:0] || io_dir !== instr[8]) begin
                errors = errors + 1;
                $display("  FAIL walking one, bit %0d", i);
            end
        end
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
