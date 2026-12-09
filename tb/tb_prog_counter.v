// tb_prog_counter.v -- self-checking unit test for prog_counter (R6, R7, Section 5.3)
`timescale 1ns/1ps
module tb_prog_counter;
    reg clk = 0, rst_n = 0, pc_en = 0, pc_load = 0;
    reg [8:0] branch_addr = 0;
    wire [8:0] pc;
    integer errors = 0, i;
    reg [8:0] model;
    prog_counter dut (.clk(clk), .rst_n(rst_n), .pc_en(pc_en), .pc_load(pc_load),
                      .branch_addr(branch_addr), .pc(pc));
    always #5 clk = ~clk;
    task check(input [8:0] exp, input [255:0] what);
        begin
            if (pc !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: pc=%03h expected %03h", what, pc, exp);
            end
        end
    endtask
    initial begin
        pc_en = 1; pc_load = 0;                       // reset must win over pc_en
        @(posedge clk); @(posedge clk); #1 check(9'h000, "synchronous reset");
        rst_n = 1;
        @(posedge clk); #1 check(9'h001, "increment");
        pc_en = 0; @(posedge clk); @(posedge clk); #1 check(9'h001, "hold when pc_en=0");
        pc_load = 1; branch_addr = 9'h155;
        @(posedge clk); #1 check(9'h001, "pc_load ignored while pc_en=0");
        pc_en = 1; @(posedge clk); #1 check(9'h155, "load branch_addr");
        pc_load = 0; branch_addr = 9'h1FF; pc_load = 1;
        @(posedge clk); #1 check(9'h1FF, "load 0x1FF");
        pc_load = 0; @(posedge clk); #1 check(9'h000, "9-bit wrap 0x1FF -> 0x000");
        // random mix against a model
        model = pc;
        for (i = 0; i < 2000; i = i + 1) begin
            pc_en = $random; pc_load = $random; branch_addr = $random;
            @(posedge clk);
            if (pc_en) model = pc_load ? branch_addr : model + 9'd1;
            #1 check(model, "random sequence");
        end
        rst_n = 0; @(posedge clk); #1 check(9'h000, "reset mid-run");
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
