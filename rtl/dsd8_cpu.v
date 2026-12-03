// dsd8_cpu.v -- the processor core: fetch, decode, execute, writeback
// Spec: Section 5.2. Port list FROZEN (tb_dsd8.v binds to these names).
//
// Contains: prog_counter, instr_decoder, register_file, alu, flags_reg,
// data_memory, control_unit, plus the small amount of glue logic below:
//   - register read-port-2 address mux (R18: rd for ST and OUT, else rs2)
//   - the writeback multiplexer (wb_sel: 0=ALU 1=DMEM 2=imm8 3=io_rdata)
//   - IN/OUT qualification with io_dir (control_unit has no io_dir input)
//   - the retire snapshot registers that drive the trace outputs
// instr_memory and io_bus sit OUTSIDE this module (tb_dsd8.v / dsd8_top).
//
// No separate instruction register exists: the PC only changes on an
// instruction's commit edge, so imem_data is stable for the whole
// multi-cycle instruction and feeds the decoder directly.

module dsd8_cpu (
    input  wire        clk,
    input  wire        rst_n,

    // ---- instruction fetch interface ----
    output wire [8:0]  imem_addr,
    input  wire [15:0] imem_data,

    // ---- I/O bus (Section 7) ----
    output wire [7:0]  io_port,
    output wire [7:0]  io_wdata,
    input  wire [7:0]  io_rdata,
    output wire        io_rd,
    output wire        io_wr,
    input  wire        io_ready,

    // ---- status and trace ----
    output wire        halted,
    output wire        retire,
    output wire [8:0]  retire_pc,
    output wire [15:0] retire_ir,
    output wire        retire_rf_we,
    output wire [2:0]  retire_rf_addr,
    output wire [7:0]  retire_rf_data,
    output wire        retire_mem_we,
    output wire [7:0]  retire_mem_addr,
    output wire [7:0]  retire_mem_data,
    output wire [3:0]  retire_flags
);

    // =================================================================
    // Fetch: program counter -> instruction memory (outside this module)
    // =================================================================
    wire [8:0] pc;
    wire       pc_en, pc_load;
    wire [8:0] addr9;

    prog_counter u_pc (
        .clk         (clk),
        .rst_n       (rst_n),
        .pc_en       (pc_en),
        .pc_load     (pc_load),
        .branch_addr (addr9),
        .pc          (pc)
    );

    assign imem_addr = pc;
    wire [15:0] instr = imem_data;   // held stable until the commit edge

    // =================================================================
    // Decode
    // =================================================================
    wire [3:0] opcode;
    wire [2:0] rd, rs1, rs2, cond;
    wire [7:0] imm8, port;
    wire       io_dir;

    instr_decoder u_dec (
        .instr  (instr),
        .opcode (opcode),
        .rd     (rd),
        .rs1    (rs1),
        .rs2    (rs2),
        .imm8   (imm8),
        .addr9  (addr9),
        .cond   (cond),
        .port   (port),
        .io_dir (io_dir)
    );

    wire is_st = (opcode == 4'h3);
    wire is_io = (opcode == 4'hE);

    // =================================================================
    // Control unit
    // =================================================================
    wire [3:0] flags;
    wire       cu_rf_we, mem_we, cu_io_rd, cu_io_wr, flags_we;
    wire [1:0] wb_sel;

    control_unit u_cu (
        .clk      (clk),
        .rst_n    (rst_n),
        .opcode   (opcode),
        .cond     (cond),
        .flags    (flags),
        .io_ready (io_ready),
        .pc_en    (pc_en),
        .pc_load  (pc_load),
        .rf_we    (cu_rf_we),
        .mem_we   (mem_we),
        .io_rd    (cu_io_rd),
        .io_wr    (cu_io_wr),
        .flags_we (flags_we),
        .wb_sel   (wb_sel),
        .halted   (halted),
        .retire   (retire)
    );

    // IN/OUT qualification (design decision D5): both are opcode 0xE.
    assign io_rd = cu_io_rd & is_io & ~io_dir;          // IN  reads the port
    assign io_wr = cu_io_wr & is_io &  io_dir;          // OUT writes the port
    wire   rf_we = cu_rf_we & ~(is_io & io_dir);        // OUT never writes a register

    // =================================================================
    // Register file (R18 operand routing)
    // =================================================================
    wire [2:0] ra1 = rs1;
    wire [2:0] ra2 = (is_st || is_io) ? rd : rs2;       // ST / OUT data comes from the rd field
    wire [7:0] rd1, rd2;
    reg  [7:0] wd;                                       // writeback-mux output

    register_file u_rf (
        .clk   (clk),
        .rst_n (rst_n),
        .ra1   (ra1),
        .ra2   (ra2),
        .rd1   (rd1),
        .rd2   (rd2),
        .we    (rf_we),
        .wa    (rd),
        .wd    (wd)
    );

    // =================================================================
    // Execute: ALU and flags
    // =================================================================
    wire [7:0] alu_result;
    wire       alu_z, alu_n, alu_c, alu_v;

    alu u_alu (
        .a      (rd1),
        .b      (rd2),
        .op     (opcode),
        .result (alu_result),
        .flag_z (alu_z),
        .flag_n (alu_n),
        .flag_c (alu_c),
        .flag_v (alu_v)
    );

    flags_reg u_flags (
        .clk       (clk),
        .rst_n     (rst_n),
        .flags_we  (flags_we),
        .flags_in  ({alu_z, alu_n, alu_c, alu_v}),
        .flags_out (flags)
    );

    // =================================================================
    // Memory: address from R[rs1], store data from R[rd-field]
    // =================================================================
    wire [7:0] dmem_rdata;

    data_memory u_dmem (
        .clk   (clk),
        .addr  (rd1),
        .we    (mem_we),
        .wdata (rd2),
        .rdata (dmem_rdata)
    );

    // =================================================================
    // I/O bus outputs
    // =================================================================
    assign io_port  = port;     // IR[7:0], held stable while waiting
    assign io_wdata = rd2;      // OUT data register (rd field), held stable

    // =================================================================
    // Writeback multiplexer
    // =================================================================
    always @(*) begin
        case (wb_sel)
            2'd0:    wd = alu_result;
            2'd1:    wd = dmem_rdata;
            2'd2:    wd = imm8;
            default: wd = io_rdata;
        endcase
    end

    // =================================================================
    // Retire snapshot (trace outputs, Section 8.2, R22, R23)
    // Captured unconditionally every cycle; retire (registered commit)
    // is high exactly in the cycle after a commit edge, so in that cycle
    // the snapshot holds the committing instruction's values. Fields are
    // zeroed when the matching write enable is low (R23).
    // =================================================================
    reg [8:0]  snap_pc;
    reg [15:0] snap_ir;
    reg        snap_rf_we;
    reg [2:0]  snap_rf_addr;
    reg [7:0]  snap_rf_data;
    reg        snap_mem_we;
    reg [7:0]  snap_mem_addr;
    reg [7:0]  snap_mem_data;

    always @(posedge clk) begin
        if (!rst_n) begin
            snap_pc       <= 9'h000;
            snap_ir       <= 16'h0000;
            snap_rf_we    <= 1'b0;
            snap_rf_addr  <= 3'd0;
            snap_rf_data  <= 8'h00;
            snap_mem_we   <= 1'b0;
            snap_mem_addr <= 8'h00;
            snap_mem_data <= 8'h00;
        end else begin
            snap_pc       <= pc;
            snap_ir       <= instr;
            snap_rf_we    <= rf_we;
            snap_rf_addr  <= rf_we  ? rd   : 3'd0;
            snap_rf_data  <= rf_we  ? wd   : 8'h00;
            snap_mem_we   <= mem_we;
            snap_mem_addr <= mem_we ? rd1  : 8'h00;
            snap_mem_data <= mem_we ? rd2  : 8'h00;
        end
    end

    assign retire_pc       = snap_pc;
    assign retire_ir       = snap_ir;
    assign retire_rf_we    = snap_rf_we;
    assign retire_rf_addr  = snap_rf_addr;
    assign retire_rf_data  = snap_rf_data;
    assign retire_mem_we   = snap_mem_we;
    assign retire_mem_addr = snap_mem_addr;
    assign retire_mem_data = snap_mem_data;
    assign retire_flags    = flags;          // flag register already updated

endmodule
