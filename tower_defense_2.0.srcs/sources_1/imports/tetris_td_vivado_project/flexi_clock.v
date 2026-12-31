`timescale 1ns / 1ps
// Added compatibility utility for the uploaded UI modules. The integrated
// design uses the 100 MHz clock with enables wherever possible.
module flexi_clock(input clk,input [31:0] my_m_value,input reset,output reg my_clk=0);
    reg [31:0] count=0;
    always @(posedge clk) begin
        if(reset) begin count<=0; my_clk<=0; end
        else if(count>=my_m_value) begin count<=0; my_clk<=~my_clk; end
        else count<=count+1'b1;
    end
endmodule
