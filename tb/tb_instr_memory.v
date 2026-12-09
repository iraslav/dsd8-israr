// tb_instr_memory.v -- self-checking test for instr_memory (R4)
// The image file is deliberately absent, so the test also proves the
// zero-fill decision: unloaded words read 0x0000 (NOP), never X.
// ("Unable to open" from $readmemh is expected here.)
`timescale 1ns/1ps
module tb_instr_memory;
    reg clk = 0;
    reg [8:0] addr = 0;
    wire [15:0] data;
    integer errors = 0, i;
    reg [15:0] pat;
    instr_memory #(.IMAGE("__no_such_image__.hex")) dut (.clk(clk), .addr(addr), .data(data));
    initial begin
        #1;
        for (i = 0; i < 512; i = i + 1) begin
            addr = i; #1;
            if (data !== 16'h0000) begin errors = errors + 1; if (errors < 5) $display("  FAIL [%03h]=%h", i, data); end
        end
        for (i = 0; i < 512; i = i + 1) begin pat = i * 16'h0101; dut.mem[i] = pat ^ 16'hA5C3; end   // backdoor preload
        for (i = 511; i >= 0; i = i - 1) begin
            addr = i; #1;
            pat = i * 16'h0101; if (data !== (pat ^ 16'hA5C3)) begin errors = errors + 1; if (errors < 5) $display("  FAIL read [%03h]", i); end
        end
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
