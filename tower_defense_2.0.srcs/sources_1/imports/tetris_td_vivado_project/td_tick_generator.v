`timescale 1ns / 1ps
// Added: one-clock enable pulses; gameplay never uses a fabric-divided clock.
module td_tick_generator #(parameter CLOCK_HZ=100000000, TICK_HZ=60)
 (input clk,reset, output reg tick);
 localparam PERIOD=(CLOCK_HZ/TICK_HZ<1)?1:CLOCK_HZ/TICK_HZ;
 reg [31:0] count;
 always @(posedge clk) begin
  if(reset) begin count<=0; tick<=0; end
  else begin
   tick<=0;
   if(count==PERIOD-1) begin count<=0; tick<=1; end
   else count<=count+1'b1;
  end
 end
endmodule
