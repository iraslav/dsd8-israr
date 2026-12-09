// instr_memory.v -- 512 x 16 read-only memory, loaded by $readmemh
// Spec: Section 5.4, R4. Port list FROZEN.
//
// Design decision: the array is zero-filled before $readmemh, so words
// beyond the end of the program read as 0x0000 (NOP) exactly like the
// golden simulator (tools/dsd8sim.py), instead of X.

module instr_memory #(
    parameter IMAGE = "program.hex"
) (
    input  wire        clk,
    input  wire [8:0]  addr,
    output wire [15:0] data
);

    reg [15:0] mem [0:511];
    integer k;

    initial begin
        for (k = 0; k < 512; k = k + 1) mem[k] = 16'h0000;
        $readmemh(IMAGE, mem);
    end

    // R4: read-only, combinational read.
    assign data = mem[addr];

    // verilator lint_off UNUSEDSIGNAL
    wire unused_clk = clk;
    // verilator lint_on UNUSEDSIGNAL

endmodule
