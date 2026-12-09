// dsd8_top.v -- system top level
// Owner: shared (whole team integrates this together)
// Spec: Section 5.1. Port list is FROZEN -- do not rename or resize.

module dsd8_top #(
    parameter IMAGE = "program.hex"
) (
    input  wire       clk,
    input  wire       rst_n,       // synchronous, active low
    input  wire [7:0] switches,    // board slide switches  -> port 0x00
    input  wire [4:0] buttons,     // {btnU,btnD,btnL,btnR,btnC} -> port 0x01
    output wire [7:0] leds,        // board LEDs             <- port 0x02
    output wire [6:0] seg,         // seven-segment segments <- port 0x10
    output wire [3:0] an,          // seven-segment digit enables
    output wire       halted       // asserted after HLT retires
);

    wire [8:0]  imem_addr;
    wire [15:0] imem_data;

    wire [7:0] io_port;
    wire [7:0] io_wdata;
    wire [7:0] io_rdata;
    wire       io_rd;
    wire       io_wr;
    wire       io_ready;

    wire [7:0] seg_value;
    wire [7:0] seg_enable;

    wire [7:0] periph_port;
    wire [7:0] periph_wdata;
    wire [7:0] periph_rdata;
    wire       periph_rd;
    wire       periph_wr;
    wire       periph_ready;

    dsd8_cpu uut (
        .clk             (clk),
        .rst_n           (rst_n),
        .imem_addr       (imem_addr),
        .imem_data       (imem_data),
        .io_port         (io_port),
        .io_wdata        (io_wdata),
        .io_rdata        (io_rdata),
        .io_rd           (io_rd),
        .io_wr           (io_wr),
        .io_ready        (io_ready),
        .halted          (halted),
        .retire          (),
        .retire_pc       (),
        .retire_ir       (),
        .retire_rf_we    (),
        .retire_rf_addr  (),
        .retire_rf_data  (),
        .retire_mem_we   (),
        .retire_mem_addr (),
        .retire_mem_data (),
        .retire_flags    ()
    );

    instr_memory #(
        .IMAGE(IMAGE)
    ) imem (
        .clk  (clk),
        .addr (imem_addr),
        .data (imem_data)
    );

    io_bus io_bus_inst (
        .clk           (clk),
        .rst_n         (rst_n),
        .io_port       (io_port),
        .io_wdata      (io_wdata),
        .io_rdata      (io_rdata),
        .io_rd         (io_rd),
        .io_wr         (io_wr),
        .io_ready      (io_ready),
        .switches      (switches),
        .buttons       (buttons),
        .leds          (leds),
        .seg_value     (seg_value),
        .seg_enable    (seg_enable),
        .periph_port   (periph_port),
        .periph_wdata  (periph_wdata),
        .periph_rdata  (periph_rdata),
        .periph_rd     (periph_rd),
        .periph_wr     (periph_wr),
        .periph_ready  (periph_ready)
    );

    dsd8_ref_peripherals peripherals (
        .clk          (clk),
        .rst_n        (rst_n),
        .periph_port  (periph_port),
        .periph_wdata (periph_wdata),
        .periph_rdata (periph_rdata),
        .periph_rd    (periph_rd),
        .periph_wr    (periph_wr),
        .periph_ready (periph_ready)
    );

    // Simple 7-seg mapping: show low nibble as hex on digit 0 when enabled.
    function [6:0] hex_to_seg;
        input [3:0] v;
        begin
            case (v)
                4'h0: hex_to_seg = 7'b1000000;
                4'h1: hex_to_seg = 7'b1111001;
                4'h2: hex_to_seg = 7'b0100100;
                4'h3: hex_to_seg = 7'b0110000;
                4'h4: hex_to_seg = 7'b0011001;
                4'h5: hex_to_seg = 7'b0010010;
                4'h6: hex_to_seg = 7'b0000010;
                4'h7: hex_to_seg = 7'b1111000;
                4'h8: hex_to_seg = 7'b0000000;
                4'h9: hex_to_seg = 7'b0010000;
                4'hA: hex_to_seg = 7'b0001000;
                4'hB: hex_to_seg = 7'b0000011;
                4'hC: hex_to_seg = 7'b1000110;
                4'hD: hex_to_seg = 7'b0100001;
                4'hE: hex_to_seg = 7'b0000110;
                4'hF: hex_to_seg = 7'b0001110;
                default: hex_to_seg = 7'b1111111;
            endcase
        end
    endfunction
    
    assign seg = hex_to_seg(seg_value[3:0]);
    assign an  = seg_enable[3:0];

endmodule
