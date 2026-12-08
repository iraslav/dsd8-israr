`timescale 1ns/1ps

module tb_uart_cpu;
    localparam integer CLKS_PER_BIT = 16;
    localparam [7:0] TRANSMIT_BYTE = 8'hA6;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg uart_rx = 1'b1;

    wire [8:0]  imem_addr;
    wire [15:0] imem_data;
    wire [7:0]  io_port;
    wire [7:0]  io_wdata;
    wire [7:0]  io_rdata;
    wire        io_rd;
    wire        io_wr;
    wire        io_ready;
    wire        halted;
    wire        retire;
    wire [7:0]  uart_rdata;
    wire        uart_ready;
    wire        uart_tx;

    reg [7:0] receive_byte = 8'h3C;
    integer retire_count = 0;
    integer errors = 0;

    always #5 clk = ~clk;

    assign io_rdata = uart_rdata;
    assign io_ready = uart_ready;

    instr_memory #(
        .IMAGE("tests/uart_cpu.hex")
    ) imem (
        .clk  (clk),
        .addr (imem_addr),
        .data (imem_data)
    );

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
        .retire          (retire),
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

    uart #(
        .CLOCK_HZ(1600),
        .BAUD_RATE(100),
        .DATA_PORT(8'hF0),
        .STATUS_PORT(8'hF1)
    ) uart_peripheral (
        .clk(clk),
        .rst_n(rst_n),
        .bus_port(io_port),
        .bus_write_data(io_wdata),
        .bus_read_data(uart_rdata),
        .bus_read(io_rd),
        .bus_write(io_wr),
        .bus_ready(uart_ready),
        .rx(uart_rx),
        .tx(uart_tx)
    );

    always @(posedge clk) begin
        if (rst_n && retire)
            retire_count = retire_count + 1;
    end

    task fail;
        input [256*8-1:0] message;
        begin
            $display("FAIL: %0s", message);
            errors = errors + 1;
        end
    endtask

    task send_uart_byte;
        input [7:0] data;
        integer index;
        begin
            @(negedge clk);
            uart_rx = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);
            for (index = 0; index < 8; index = index + 1) begin
                @(negedge clk);
                uart_rx = data[index];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            @(negedge clk);
            uart_rx = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task verify_uart_tx;
        integer index;
        begin
            wait (uart_tx == 1'b0);
            repeat (CLKS_PER_BIT / 2) @(posedge clk);
            if (uart_tx !== 1'b0) fail("UART start bit incorrect");
            for (index = 0; index < 8; index = index + 1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                if (uart_tx !== TRANSMIT_BYTE[index])
                    fail("UART transmit bit incorrect");
            end
            repeat (CLKS_PER_BIT) @(posedge clk);
            if (uart_tx !== 1'b1) fail("UART stop bit incorrect");
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        fork
            begin
                verify_uart_tx();
            end
            begin
                wait (io_rd && io_port == 8'hF0);
                wait (uart_peripheral.tx_state == 2'd0);
                send_uart_byte(receive_byte);
            end
        join

        wait (halted);
        @(posedge clk);
        #1;
        if (retire_count != 5)
            fail("expected five retired instructions");
        if (uut.u_rf.registers[2] != receive_byte)
            fail("CPU did not receive expected UART data");
        if (uut.u_rf.registers[3] != 8'h01)
            fail("UART status did not report TX ready/RX cleared");

        if (errors == 0) $display("TESTBENCH: PASS");
        else $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end

    initial begin
        #100000;
        $display("TESTBENCH: FAIL (timeout)");
        $finish;
    end
endmodule
