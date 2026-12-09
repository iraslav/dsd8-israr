// alu.v -- arithmetic, logic, shifts, and the four flag outputs
// Owner: member B -- this is YOUR module; you are individually exmained 
module alu (
    input wire [3:0] opcode,
    input wire [7:0] operand_a,
    input wire [7:0] operand_b,
    output reg [7:0] result,
    output reg zero,
    output reg negative,
    output reg carry,
    output reg overflow
);
    reg [8:0] wide_result;

    always @* begin
        result = 8'h00;
        zero = 1'b0;
        negative = 1'b0;
        carry = 1'b0;
        overflow = 1'b0;
        wide_result = 9'h000;

        case (opcode)
            4'h4: begin
                wide_result = {1'b0, operand_a} + {1'b0, operand_b};
                result = wide_result[7:0];
                carry = wide_result[8];
                overflow = (~(operand_a[7] ^ operand_b[7])) &
                           (operand_a[7] ^ result[7]);
            end
            4'h5, 4'hB: begin
                result = operand_a - operand_b;
                carry = operand_a >= operand_b;
                overflow = (operand_a[7] ^ operand_b[7]) &
                           (operand_a[7] ^ result[7]);
            end
            4'h6: result = operand_a & operand_b;
            4'h7: result = operand_a | operand_b;
            4'h8: result = operand_a ^ operand_b;
            4'h9: begin
                result = {operand_a[6:0], 1'b0};
                carry = operand_a[7];
            end
            4'hA: begin
                result = {1'b0, operand_a[7:1]};
                carry = operand_a[0];
            end
            default: result = 8'h00;
        endcase

        if (opcode >= 4'h4 && opcode <= 4'hB) begin
            zero = (result == 8'h00);
            negative = result[7];
        end
    end
endmodule
