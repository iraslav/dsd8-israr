// instr_memory.v -- 512 x 16-bit instruction ROM, loaded from a hex file
// Spec: Section 5.4. Port list matches the conformance harness (tb_dsd8.v).
//
// IMAGE is overridden per run by scripts/run_conformance.py via
// -Ptb_dsd8.imem.IMAGE="...". The file is a $readmemh hex image, one
// 16-bit word per line (see tools/assembler.py).

module instr_memory #(
    parameter IMAGE = "program.hex"
) (
    input  wire        clk,
    input  wire [8:0]  addr,
    output wire [15:0] data
);
    reg [15:0] mem [0:511];
    integer i;

    initial begin
        for (i = 0; i < 512; i = i + 1)
            mem[i] = 16'h0000;
        if (IMAGE != "")
            $readmemh(IMAGE, mem);
    end

    assign data = mem[addr];

    // clk is unused (combinational read) but kept for harness compatibility.
    // verilator lint_off UNUSED
    wire _unused_clk = clk;
    // verilator lint_on UNUSED
endmodule
