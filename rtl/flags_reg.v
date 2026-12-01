// flags_reg.v -- the architectural Z, N, C, V registers
// Owner: member B -- this is YOUR module; you are individually examined
// on it at the oral defence.
// Spec: Section 5.8. Port list is FROZEN. Updated only by the eight
// flag-setting instructions (Section 2.3.3): ADD, SUB, AND, OR, XOR,
// SHL, SHR, CMP. Every other instruction -- including LD -- leaves all
module flags_reg (
    input wire clk,
    input wire reset,
    input wire write_enable,
    input wire [3:0] flags_in,
    output reg [3:0] flags
);
    always @(posedge clk) begin
        if (reset)
            flags <= 4'b0000;
        else if (write_enable)
            flags <= flags_in;
    end
endmodule
