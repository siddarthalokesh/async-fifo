`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2026 05:00:41 AM
// Design Name: 
// Module Name: async_fifo
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module async_fifo #(
    parameter DEPTH = 8,
    parameter WIDTH = 8,
    parameter PTR_WIDTH = 4          // $clog2(DEPTH) + 1
) (
    // Write domain
    input                    wr_clk,
    input                    wr_rst,
    input                    wr_en,
    input      [WIDTH-1:0]   wr_data,
    output                   full,

    // Read domain
    input                    rd_clk,
    input                    rd_rst,
    input                    rd_en,
    output     [WIDTH-1:0]   rd_data,
    output                   empty
);

    // Internal wires
    wire [PTR_WIDTH-1:0] wr_ptr_bin, wr_ptr_gray;
    wire [PTR_WIDTH-1:0] rd_ptr_bin, rd_ptr_gray;
    wire [PTR_WIDTH-1:0] wr_ptr_gray_sync;   // wr_ptr_gray, synced INTO read domain
    wire [PTR_WIDTH-1:0] rd_ptr_gray_sync;   // rd_ptr_gray, synced INTO write domain

    wire wr_en_actual = wr_en && !full;
    wire rd_en_actual = rd_en && !empty;

    // ---- Write pointer (write domain) ----
    gray_ptr_counter #(.PTR_WIDTH(PTR_WIDTH)) wr_ptr_inst (
        .clk      (wr_clk),
        .rst      (wr_rst),
        .en       (wr_en_actual),
        .bin_ptr  (wr_ptr_bin),
        .gray_ptr (wr_ptr_gray)
    );

    // ---- Read pointer (read domain) ----
    gray_ptr_counter #(.PTR_WIDTH(PTR_WIDTH)) rd_ptr_inst (
        .clk      (rd_clk),
        .rst      (rd_rst),
        .en       (rd_en_actual),
        .bin_ptr  (rd_ptr_bin),
        .gray_ptr (rd_ptr_gray)
    );

    // ---- Synchronizer: bring rd_ptr_gray INTO write domain (for full check) ----
    sync_2ff #(.WIDTH(PTR_WIDTH)) sync_rd_to_wr (
        .dest_clk (wr_clk),
        .dest_rst (wr_rst),
        .async_in (rd_ptr_gray),
        .sync_out (rd_ptr_gray_sync)
    );

    // ---- Synchronizer: bring wr_ptr_gray INTO read domain (for empty check) ----
    sync_2ff #(.WIDTH(PTR_WIDTH)) sync_wr_to_rd (
        .dest_clk (rd_clk),
        .dest_rst (rd_rst),
        .async_in (wr_ptr_gray),
        .sync_out (wr_ptr_gray_sync)
    );

    // ---- Dual-port RAM ----
    dual_port_ram #(.DEPTH(DEPTH), .WIDTH(WIDTH)) ram_inst (
        .wr_clk  (wr_clk),
        .wr_en   (wr_en_actual),
        .wr_addr (wr_ptr_bin[PTR_WIDTH-2:0]),   // lower 3 bits only - address, not wrap bit
        .wr_data (wr_data),
        .rd_clk  (rd_clk),
        .rd_addr (rd_ptr_bin[PTR_WIDTH-2:0]),
        .rd_data (rd_data)
    );

    // ---- FULL logic (write domain) - from Brick 6 formula ----
    assign full = (wr_ptr_gray == {~rd_ptr_gray_sync[PTR_WIDTH-1:PTR_WIDTH-2],
                                     rd_ptr_gray_sync[PTR_WIDTH-3:0]});

    // ---- EMPTY logic (read domain) - direct equality ----
    assign empty = (rd_ptr_gray == wr_ptr_gray_sync);

endmodule
