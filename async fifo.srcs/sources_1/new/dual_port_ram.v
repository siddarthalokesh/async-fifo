`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2026 05:05:23 AM
// Design Name: 
// Module Name: dual_port_ram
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

module dual_port_ram #(
    parameter DEPTH = 8,   // number of storage locations
    parameter WIDTH = 8    // bits per location
) (
    // Write port
    input                       wr_clk,
    input                       wr_en,
    input      [$clog2(DEPTH)-1:0] wr_addr,
    input      [WIDTH-1:0]      wr_data,

    // Read port
    input                       rd_clk,
    input      [$clog2(DEPTH)-1:0] rd_addr,
    output reg [WIDTH-1:0]      rd_data
);

    // The actual memory array
    reg [WIDTH-1:0] mem [0:DEPTH-1];

    // Write logic - write domain
    always @(posedge wr_clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;
    end

    // Read logic - read domain
    always @(posedge rd_clk) begin
        rd_data <= mem[rd_addr];
    end

endmodule