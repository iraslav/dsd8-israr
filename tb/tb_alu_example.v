`timescale 1ns/1ps
module tb_alu;
    reg [3:0] opcode;
    reg [7:0] a;
    reg [7:0] b;
    wire [7:0] result;
    wire zero;
    wire negative;
    wire carry;
    wire overflow;
    reg [7:0] expected_result;
    reg expected_zero;
    reg expected_negative;
    reg expected_carry;
    reg expected_overflow;
    reg [8:0] wide;
    integer op;
    integer left;
    integer right;

    alu dut (
        .opcode(opcode), .operand_a(a), .operand_b(b), .result(result),
        .zero(zero), .negative(negative), .carry(carry), .overflow(overflow)
    );

    task check;
        input [3:0] test_opcode;
        input [7:0] test_a;
        input [7:0] test_b;
        begin
            opcode = test_opcode;
            a = test_a;
            b = test_b;
            expected_result = 8'h00;
            expected_zero = 1'b0;
            expected_negative = 1'b0;
            expected_carry = 1'b0;
            expected_overflow = 1'b0;
            wide = 9'h000;
            case (test_opcode)
                4'h4: begin
                    wide = {1'b0, test_a} + {1'b0, test_b};
                    expected_result = wide[7:0];
                    expected_carry = wide[8];
                    expected_overflow = (~(test_a[7] ^ test_b[7])) &
                                        (test_a[7] ^ expected_result[7]);
                end
                4'h5, 4'hB: begin
                    expected_result = test_a - test_b;
                    expected_carry = test_a >= test_b;
                    expected_overflow = (test_a[7] ^ test_b[7]) &
                                        (test_a[7] ^ expected_result[7]);
                end
                4'h6: expected_result = test_a & test_b;
                4'h7: expected_result = test_a | test_b;
                4'h8: expected_result = test_a ^ test_b;
                4'h9: begin
                    expected_result = {test_a[6:0], 1'b0};
                    expected_carry = test_a[7];
                end
                4'hA: begin
                    expected_result = {1'b0, test_a[7:1]};
                    expected_carry = test_a[0];
                end
                default: $fatal(1, "invalid ALU operation");
            endcase
            expected_zero = expected_result == 8'h00;
            expected_negative = expected_result[7];
            #1;
            if ({result, zero, negative, carry, overflow} !==
                {expected_result, expected_zero, expected_negative,
                 expected_carry, expected_overflow})
                $fatal(1, "ALU mismatch op=%h a=%h b=%h got=%h %b%b%b%b expected=%h %b%b%b%b",
                       test_opcode, test_a, test_b, result, zero, negative,
                       carry, overflow, expected_result, expected_zero,
                       expected_negative, expected_carry, expected_overflow);
        end
    endtask

    initial begin
        for (op = 4; op <= 11; op = op + 1)
            for (left = 0; left < 256; left = left + 1)
                for (right = 0; right < 256; right = right + 1)
                    check(op[3:0], left[7:0], right[7:0]);
        $display("PASS: exhaustive ALU check (65,536 operand pairs per operation)");
        $finish;
    end
endmodule
