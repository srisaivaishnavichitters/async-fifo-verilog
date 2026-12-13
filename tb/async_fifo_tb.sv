`timescale 1ns/1ps

module async_fifo_tb;
    localparam DATA_WIDTH = 8;
    localparam ADDR_WIDTH = 3;
    localparam DEPTH = 1 << ADDR_WIDTH;

    reg write_clk = 1'b0;
    reg read_clk = 1'b0;
    reg rst_n = 1'b0;
    reg write_en = 1'b0;
    reg read_en = 1'b0;
    reg [DATA_WIDTH-1:0] data_in = {DATA_WIDTH{1'b0}};
    wire [DATA_WIDTH-1:0] data_out;
    wire full;
    wire empty;

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .write_clk(write_clk),
        .read_clk(read_clk),
        .rst_n(rst_n),
        .write_en(write_en),
        .data_in(data_in),
        .read_en(read_en),
        .data_out(data_out),
        .full(full),
        .empty(empty)
    );

    // Intentionally unrelated clock periods.
    always #5 write_clk = ~write_clk;
    always #7 read_clk = ~read_clk;

    task write_word;
        input [DATA_WIDTH-1:0] value;
        begin
            @(negedge write_clk);
            while (full)
                @(negedge write_clk);
            data_in = value;
            write_en = 1'b1;
            @(negedge write_clk);
            write_en = 1'b0;
        end
    endtask

    task read_and_check;
        input [DATA_WIDTH-1:0] expected;
        reg [DATA_WIDTH-1:0] observed;
        begin
            @(negedge read_clk);
            while (empty)
                @(negedge read_clk);
            observed = data_out;
            if (observed !== expected)
                $fatal(1, "Data mismatch: expected %02x, got %02x", expected, observed);
            read_en = 1'b1;
            @(negedge read_clk);
            read_en = 1'b0;
        end
    endtask

    task producer;
        input integer count;
        input integer first_value;
        integer index;
        begin
            for (index = 0; index < count; index = index + 1)
                write_word((first_value + index) & 8'hff);
        end
    endtask

    task consumer;
        input integer count;
        input integer first_value;
        integer index;
        begin
            for (index = 0; index < count; index = index + 1)
                read_and_check((first_value + index) & 8'hff);
        end
    endtask

    integer i;
    initial begin
        $dumpfile("build/async_fifo.vcd");
        $dumpvars(0, async_fifo_tb);

        #37 rst_n = 1'b1;
        repeat (6) @(posedge write_clk);
        repeat (3) @(posedge read_clk);

        if (full !== 1'b0 || empty !== 1'b1)
            $fatal(1, "Incorrect flags after reset: full=%b empty=%b", full, empty);

        // Fill to capacity, verify full, and prove a blocked write is discarded.
        for (i = 0; i < DEPTH; i = i + 1)
            write_word(i);
        @(negedge write_clk);
        if (full !== 1'b1)
            $fatal(1, "FIFO did not assert full after %0d writes", DEPTH);
        data_in = 8'hee;
        write_en = 1'b1;
        @(negedge write_clk);
        write_en = 1'b0;
        if (full !== 1'b1)
            $fatal(1, "FIFO unexpectedly cleared full while no reads occurred");

        for (i = 0; i < DEPTH; i = i + 1)
            read_and_check(i);
        @(negedge read_clk);
        if (empty !== 1'b1)
            $fatal(1, "FIFO did not assert empty after draining");

        // Exercise concurrent traffic and pointer wraparound.
        fork
            producer(64, 16);
            consumer(64, 16);
        join

        if (empty !== 1'b1 || full !== 1'b0)
            $fatal(1, "Unexpected final flags: full=%b empty=%b", full, empty);

        $display("PASS: asynchronous FIFO directed, full/empty, and concurrent tests");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Simulation timeout");
    end
endmodule
