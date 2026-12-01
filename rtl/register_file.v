// register_file.v -- 8 x 8 registers, two read ports, one write port
// Owner: member B -- this is YOUR module; you are individually examined
// on it at the oral defence.
// Spec: Section 5.6. Port list is FROZEN.
//
// What is required (R14):
//   - all eight registers clear to 0x00 on reset
//   - reads are combinational
//   - a write and a read of the same register on the same cycle return
//     the OLD value on the read ports; the new value is visible from
//     the next cycle onward (do not add write-through forwarding you
//     were not asked for -- it will not match the reference)
//
module register_file (
    input wire clk,
    input wire reset,
    input wire [2:0] read_address_a,
    input wire [2:0] read_address_b,
    output wire [7:0] read_data_a,
    output wire [7:0] read_data_b,
    input wire write_enable,
    input wire [2:0] write_address,
    input wire [7:0] write_data
);
    reg [7:0] registers [0:7];
    integer i;

    assign read_data_a = registers[read_address_a];
    assign read_data_b = registers[read_address_b];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 8; i = i + 1)
                registers[i] <= 8'h00;
        end else if (write_enable) begin
            registers[write_address] <= write_data;
        end
    end
endmodule
