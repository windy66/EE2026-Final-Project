`timescale 1ns / 1ps
// Added: two-stage synchronizer and a 10 ms stable-input button filter.
module td_button #(parameter CLOCK_HZ=100000000)
 (input clk,reset,button, output reg pressed, output reg level);
 localparam DEBOUNCE_CYCLES=(CLOCK_HZ/100<1)?1:CLOCK_HZ/100;
 (* ASYNC_REG="TRUE" *) reg sync1,sync2;
 reg [31:0] count;
 always @(posedge clk) begin
  if(reset) begin sync1<=0;sync2<=0;count<=0;pressed<=0;level<=0;end
  else begin
   sync1<=button;sync2<=sync1;pressed<=0;
   if(sync2==level) count<=0;
   else if(count==DEBOUNCE_CYCLES-1) begin
    level<=sync2;pressed<=sync2;count<=0;
   end else count<=count+1'b1;
  end
 end
endmodule
