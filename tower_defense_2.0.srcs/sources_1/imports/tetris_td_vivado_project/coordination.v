`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 28.09.2026 16:11:13
// Design Name: 
// Module Name: coordination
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


module coordination(input [12:0] my_pixel_index, output [6:0] X, output [5:0] Y);

    assign X = my_pixel_index % 96;
    assign Y = my_pixel_index / 96;

endmodule
