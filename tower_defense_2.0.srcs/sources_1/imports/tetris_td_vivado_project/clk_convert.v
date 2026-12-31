`timescale 1ns / 1ps
// Retained divider utility. Fixed the supplied uninitialized clk_rate register.
// Integrated game logic uses clock enables; do not use this as a game clock.
module clk_convert(input [31:0] m,input basys_clock,output reg clk_rate=0);
    reg [31:0] count=0;
    always @(posedge basys_clock) begin
        if(count>=m) begin count<=0; clk_rate<=~clk_rate; end
        else count<=count+1'b1;
    end
endmodule
