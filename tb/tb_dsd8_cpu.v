// tb_dsd8_cpu.v -- self-checking integration test for dsd8_cpu
// A behavioural instruction ROM and a behavioural SLOW-ECHO-style peripheral with
// RANDOM 0-9 cycle stalls surround the core. The program is Appendix B.1's
// multiply followed by an I/O round trip and a store/load. Checks:
//   - final architectural state (registers, flags, memory, LEDs) vs hand-derived values
//   - exactly 56 retire pulses, never two in consecutive cycles
//   - the I/O request is held stable (port/data) while io_ready = 0 (R19)
//   - no architectural state changes while stalled (R11)
//   - after halted: no further retire, PC frozen (R8, R9)
`timescale 1ns/1ps
module tb_dsd8_cpu;
    reg clk = 0, rst_n = 0;
    wire [8:0] imem_addr; reg [15:0] rom [0:511];
    wire [15:0] imem_data = rom[imem_addr];
    wire [7:0] io_port, io_wdata; reg [7:0] io_rdata;
    wire io_rd, io_wr; reg io_ready;
    wire halted, retire, retire_rf_we, retire_mem_we;
    wire [8:0] retire_pc; wire [15:0] retire_ir; wire [2:0] retire_rf_addr;
    wire [7:0] retire_rf_data, retire_mem_addr, retire_mem_data; wire [3:0] retire_flags;
    integer errors = 0, i, retires = 0, last_retire = -10, cyc = 0, stall_left = 0, stalls_seen = 0;
    reg [7:0] echo_reg = 0, leds = 0;
    reg [7:0] held_port, held_wdata; reg in_req = 0;
    reg [8:0] pc_at_stall;

    dsd8_cpu dut (.clk(clk), .rst_n(rst_n), .imem_addr(imem_addr), .imem_data(imem_data),
        .io_port(io_port), .io_wdata(io_wdata), .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr),
        .io_ready(io_ready), .halted(halted), .retire(retire), .retire_pc(retire_pc), .retire_ir(retire_ir),
        .retire_rf_we(retire_rf_we), .retire_rf_addr(retire_rf_addr), .retire_rf_data(retire_rf_data),
        .retire_mem_we(retire_mem_we), .retire_mem_addr(retire_mem_addr), .retire_mem_data(retire_mem_data),
        .retire_flags(retire_flags));
    always #5 clk = ~clk;

    task fail(input [511:0] msg); begin errors = errors + 1; if (errors < 20) $display("  FAIL @cycle %0d: %0s", cyc, msg); end endtask

    // behavioural peripheral: random stall 0-9 cycles per request, ready only while requested
    always @(*) begin
        io_ready = (io_rd || io_wr) && in_req && (stall_left == 0);
        io_rdata = (io_port == 8'h40) ? echo_reg : 8'h00;
    end
    always @(posedge clk) begin
        cyc <= cyc + 1;
        if ((io_rd || io_wr) && !in_req) begin
            in_req <= 1; stall_left <= ($random & 32'h7FFFFFFF) % 10;
            held_port <= io_port; held_wdata <= io_wdata; pc_at_stall <= imem_addr;
        end else if (in_req) begin
            if (io_port !== held_port || (io_wr && io_wdata !== held_wdata)) fail("port/data not stable during request");
            if (imem_addr !== pc_at_stall) fail("PC moved while waiting for io_ready");
            if (stall_left != 0) begin stall_left <= stall_left - 1; stalls_seen <= stalls_seen + 1; end
            if (io_ready) begin
                in_req <= 0;
                if (io_wr && io_port == 8'h40) echo_reg <= io_wdata;
                if (io_wr && io_port == 8'h02) leds <= io_wdata;
            end
        end
        if (rst_n && retire) begin
            retires <= retires + 1;
            if (cyc == last_retire + 1) fail("two retire pulses in consecutive cycles");
            last_retire <= cyc;
        end
    end

    initial begin
        for (i = 0; i < 512; i = i + 1) rom[i] = 16'h0000;
        rom[0]=16'h120D; rom[1]=16'h1407; rom[2]=16'h1600; rom[3]=16'h1801; rom[4]=16'h1A00;
        rom[5]=16'hB0A8; rom[6]=16'hD00A; rom[7]=16'h46C8; rom[8]=16'h54A0; rom[9]=16'hC004;
        rom[10]=16'hE740; rom[11]=16'hEC40; rom[12]=16'h1E80; rom[13]=16'h3DC0; rom[14]=16'h21C0;
        rom[15]=16'hE102; rom[16]=16'hF000;
        repeat (4) @(posedge clk); rst_n = 1;
        wait (halted === 1'b1);
        repeat (30) @(posedge clk);
        #1;
        if (retires != 56) fail("retire count (expected 56 = 51 multiply - 2 + 7)");
        if (dut.u_rf.regs[3] !== 8'd91) fail("R3 != 91");
        if (dut.u_rf.regs[6] !== 8'd91) fail("R6 (IN from SLOW_ECHO) != 91");
        if (dut.u_rf.regs[0] !== 8'd91) fail("R0 (LD back) != 91");
        if (dut.u_rf.regs[2] !== 8'd0 || dut.u_rf.regs[7] !== 8'h80) fail("R2 / R7");
        if (dut.u_dmem.mem[8'h80] !== 8'd91) fail("DMEM[0x80] != 91");
        if (leds !== 8'h5B) fail("LEDS != 0x5B");
        if (dut.u_flags.flags_out !== 4'b1010) fail("final flags (Z=1 C=1 from the last CMP)");
        if (imem_addr !== 9'h010) fail("PC must hold the HLT address");
        $display("I/O stall cycles observed: %0d", stalls_seen);
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
    initial begin #2000000; $display("TESTBENCH: FAIL (timeout)"); $finish; end
endmodule
