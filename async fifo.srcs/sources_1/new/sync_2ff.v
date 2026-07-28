`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2026 05:06:12 AM
// Design Name: 
// Module Name: sync_2ff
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


module sync_2ff #(parameter WIDTH = 4) (
    input                   dest_clk,
    input                   dest_rst,
    input      [WIDTH-1:0]  async_in,
    output reg [WIDTH-1:0]  sync_out
);

    reg [WIDTH-1:0] ff1;

    always @(posedge dest_clk or posedge dest_rst) begin
        if (dest_rst) begin
            ff1      <= 0;
            sync_out <= 0;
        end else begin
            ff1      <= async_in;   // first flop - may go metastable
            sync_out <= ff1;        // second flop - stable output
        end
    end

endmodule
