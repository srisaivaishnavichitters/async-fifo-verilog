`timescale 1ns/1ps

module async_fifo #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 4
) (
    input  wire                  write_clk,
    input  wire                  read_clk,
    input  wire                  rst_n,
    input  wire                  write_en,
    input  wire [DATA_WIDTH-1:0] data_in,
    input  wire                  read_en,
    output wire [DATA_WIDTH-1:0] data_out,
    output reg                   full,
    output reg                   empty
);

    localparam PTR_WIDTH = ADDR_WIDTH + 1;
    localparam DEPTH = 1 << ADDR_WIDTH;

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    reg [1:0] write_reset_sync;
    reg [1:0] read_reset_sync;
    wire write_rst_n = write_reset_sync[1];
    wire read_rst_n = read_reset_sync[1];

    reg [PTR_WIDTH-1:0] write_bin;
    reg [PTR_WIDTH-1:0] write_gray;
    reg [PTR_WIDTH-1:0] read_bin;
    reg [PTR_WIDTH-1:0] read_gray;

    (* ASYNC_REG = "TRUE" *) reg [PTR_WIDTH-1:0] read_gray_sync1;
    (* ASYNC_REG = "TRUE" *) reg [PTR_WIDTH-1:0] read_gray_sync2;
    (* ASYNC_REG = "TRUE" *) reg [PTR_WIDTH-1:0] write_gray_sync1;
    (* ASYNC_REG = "TRUE" *) reg [PTR_WIDTH-1:0] write_gray_sync2;

    wire write_take = write_en && !full;
    wire read_take  = read_en && !empty;

    wire [PTR_WIDTH-1:0] write_bin_next;
    wire [PTR_WIDTH-1:0] read_bin_next;
    wire [PTR_WIDTH-1:0] write_gray_next;
    wire [PTR_WIDTH-1:0] read_gray_next;

    assign write_bin_next  = write_bin + write_take;
    assign read_bin_next   = read_bin + read_take;
    assign write_gray_next = (write_bin_next >> 1) ^ write_bin_next;
    assign read_gray_next  = (read_bin_next >> 1) ^ read_bin_next;

    function [PTR_WIDTH-1:0] full_compare_target;
        input [PTR_WIDTH-1:0] gray_pointer;
        begin
            full_compare_target = gray_pointer;
            full_compare_target[PTR_WIDTH-1] = ~gray_pointer[PTR_WIDTH-1];
            full_compare_target[PTR_WIDTH-2] = ~gray_pointer[PTR_WIDTH-2];
        end
    endfunction

    assign data_out = mem[read_bin[ADDR_WIDTH-1:0]];

    // Asynchronous assertion and per-domain synchronous reset deassertion.
    always @(posedge write_clk or negedge rst_n) begin
        if (!rst_n)
            write_reset_sync <= 2'b00;
        else
            write_reset_sync <= {write_reset_sync[0], 1'b1};
    end

    always @(posedge read_clk or negedge rst_n) begin
        if (!rst_n)
            read_reset_sync <= 2'b00;
        else
            read_reset_sync <= {read_reset_sync[0], 1'b1};
    end

    // Synchronize the read pointer into the write clock domain.
    always @(posedge write_clk or negedge write_rst_n) begin
        if (!write_rst_n) begin
            read_gray_sync1 <= {PTR_WIDTH{1'b0}};
            read_gray_sync2 <= {PTR_WIDTH{1'b0}};
        end else begin
            read_gray_sync1 <= read_gray;
            read_gray_sync2 <= read_gray_sync1;
        end
    end

    // Synchronize the write pointer into the read clock domain.
    always @(posedge read_clk or negedge read_rst_n) begin
        if (!read_rst_n) begin
            write_gray_sync1 <= {PTR_WIDTH{1'b0}};
            write_gray_sync2 <= {PTR_WIDTH{1'b0}};
        end else begin
            write_gray_sync1 <= write_gray;
            write_gray_sync2 <= write_gray_sync1;
        end
    end

    always @(posedge write_clk or negedge write_rst_n) begin
        if (!write_rst_n) begin
            write_bin  <= {PTR_WIDTH{1'b0}};
            write_gray <= {PTR_WIDTH{1'b0}};
            full       <= 1'b0;
        end else begin
            if (write_take)
                mem[write_bin[ADDR_WIDTH-1:0]] <= data_in;

            write_bin  <= write_bin_next;
            write_gray <= write_gray_next;
            full       <= (write_gray_next == full_compare_target(read_gray_sync2));
        end
    end

    always @(posedge read_clk or negedge read_rst_n) begin
        if (!read_rst_n) begin
            read_bin  <= {PTR_WIDTH{1'b0}};
            read_gray <= {PTR_WIDTH{1'b0}};
            empty     <= 1'b1;
        end else begin
            read_bin  <= read_bin_next;
            read_gray <= read_gray_next;
            empty     <= (read_gray_next == write_gray_sync2);
        end
    end

endmodule
