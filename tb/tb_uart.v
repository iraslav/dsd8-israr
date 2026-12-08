`timescale 1ns/1ps

module tb_uart;
    localparam integer CLKS_PER_BIT = 16;
    localparam [7:0] TRANSMIT_BYTE = 8'hA5;
    localparam [7:0] RECEIVE_BYTE = 8'h5A;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [7:0] bus_port = 8'h00;
    reg [7:0] bus_write_data = 8'h00;
    reg bus_read = 1'b0;
    reg bus_write = 1'b0;
    reg rx = 1'b1;
    wire [7:0] bus_read_data;
    wire bus_ready;
    wire tx;
    reg [7:0] captured_byte;
    integer errors = 0;
    integer bit_index;

    always #5 clk = ~clk;

    uart #(
        .CLOCK_HZ(1600),
        .BAUD_RATE(100),
        .DATA_PORT(8'hF0),
        .STATUS_PORT(8'hF1)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .bus_port(bus_port),
        .bus_write_data(bus_write_data),
        .bus_read_data(bus_read_data),
        .bus_read(bus_read),
        .bus_write(bus_write),
        .bus_ready(bus_ready),
        .rx(rx),
        .tx(tx)
    );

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
            rx = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);
            for (index = 0; index < 8; index = index + 1) begin
                @(negedge clk);
                rx = data[index];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            @(negedge clk);
            rx = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task bus_write_byte;
        input [7:0] port;
        input [7:0] data;
        integer timeout;
        begin
            @(negedge clk);
            bus_port = port;
            bus_write_data = data;
            bus_write = 1'b1;
            timeout = 0;
            while (!bus_ready && timeout < 10000) begin
                @(posedge clk);
                timeout = timeout + 1;
            end
            if (!bus_ready) fail("bus write did not become ready");
            @(negedge clk);
            bus_write = 1'b0;
            bus_port = 8'h00;
            bus_write_data = 8'h00;
        end
    endtask

    task bus_read_byte;
        input [7:0] port;
        output [7:0] data;
        integer timeout;
        begin
            @(negedge clk);
            bus_port = port;
            bus_read = 1'b1;
            timeout = 0;
            while (!bus_ready && timeout < 10000) begin
                @(posedge clk);
                timeout = timeout + 1;
            end
            if (!bus_ready) fail("bus read did not become ready");
            data = bus_read_data;
            @(negedge clk);
            bus_read = 1'b0;
            bus_port = 8'h00;
        end
    endtask

    initial begin
        captured_byte = 8'h00;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        bus_write_byte(8'hF0, TRANSMIT_BYTE);
        wait (tx == 1'b0);
        repeat (CLKS_PER_BIT / 2) @(posedge clk);
        if (tx !== 1'b0) fail("UART start bit incorrect");
        for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
            repeat (CLKS_PER_BIT) @(posedge clk);
            captured_byte[bit_index] = tx;
        end
        repeat (CLKS_PER_BIT) @(posedge clk);
        if (tx !== 1'b1) fail("UART stop bit incorrect");
        if (captured_byte !== TRANSMIT_BYTE)
            fail("UART transmit byte mismatch");

        @(negedge clk);
        bus_port = 8'hF1;
        bus_read = 1'b1;
        @(posedge clk);
        #1;
        if (!bus_ready || bus_read_data[0] !== 1'b1)
            fail("UART status did not report TX ready");
        @(negedge clk);
        bus_read = 1'b0;

        send_uart_byte(RECEIVE_BYTE);
        repeat (2) @(posedge clk);
        @(negedge clk);
        bus_port = 8'hF1;
        bus_read = 1'b1;
        @(posedge clk);
        #1;
        if (!bus_ready || bus_read_data[1] !== 1'b1)
            fail("UART status did not report RX valid");
        @(negedge clk);
        bus_read = 1'b0;

        bus_read_byte(8'hF0, captured_byte);
        if (captured_byte !== RECEIVE_BYTE)
            fail("UART receive byte mismatch");

        @(negedge clk);
        bus_port = 8'hF1;
        bus_read = 1'b1;
        @(posedge clk);
        #1;
        if (!bus_ready || bus_read_data[1] !== 1'b0)
            fail("UART status did not clear RX valid after read");
        @(negedge clk);
        bus_read = 1'b0;
        bus_port = 8'h00;

        if (errors == 0) begin
            $display("TESTBENCH: PASS");
        end else begin
            $display("TESTBENCH: FAIL (%0d errors)", errors);
        end
        $finish;
    end

    initial begin
        #100000;
        $display("TESTBENCH: FAIL (timeout)");
        $finish;
    end

    initial begin
        $dumpfile("build/tb_uart.vcd");
        $dumpvars(0, tb_uart);
    end
endmodule
