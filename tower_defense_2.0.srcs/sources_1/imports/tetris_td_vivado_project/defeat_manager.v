`timescale 1ns / 1ps
// Retained optional defeat-delay helper, now enabled by tick on a shared
// clock. The integrated top may use base_destroyed immediately instead.
module defeat_manager #(parameter DEFEAT_TICKS=60)(
    input clk, reset, tick, base_destroyed,
    output reg defeat_active
);
    reg [15:0] delay_count;
    always @(posedge clk) begin
        if (reset || !base_destroyed) begin delay_count<=0; defeat_active<=0; end
        else if (tick && !defeat_active) begin
            if (delay_count>=DEFEAT_TICKS-1) defeat_active<=1;
            else delay_count<=delay_count+1'b1;
        end
    end
endmodule
