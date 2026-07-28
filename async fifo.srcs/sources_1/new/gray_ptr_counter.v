`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2026 05:01:24 AM
// Design Name: 
// Module Name: gray_ptr_counter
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


module gray_ptr_counter #(
    parameter PTR_WIDTH = 4   // 1 extra wrap bit + 3 address bits, for DEPTH=8
) (
    input                        clk,
    input                        rst,
    input                        en,          // increment pointer when high
    output reg [PTR_WIDTH-1:0]   bin_ptr,     // binary pointer (for RAM addressing)
    output     [PTR_WIDTH-1:0]   gray_ptr     // gray-coded pointer (for CDC)
);

    // Binary pointer: increments by 1 every time 'en' is high
    always @(posedge clk or posedge rst) begin
        if (rst)
            bin_ptr <= 0;
        else if (en)
            bin_ptr <= bin_ptr + 1'b1;
    end

    // Gray code conversion - combinational, always reflects current bin_ptr
    assign gray_ptr = bin_ptr ^ (bin_ptr >> 1);

endmodule
