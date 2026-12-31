`timescale 1ns / 1ps
// Adapted from enemy_spawn_interval. First spawn can occur immediately;
// subsequent accepted spawns are at least INTERVAL_TICKS game ticks apart.
// Holding ready while all slots are full does not lose a wave enemy.
module enemy_spawn_interval #(parameter INTERVAL_TICKS=60)(
    input clk, reset, tick, enable, accept,
    output ready
);
    reg [15:0] countdown;
    assign ready = enable && tick && countdown==0;
    always @(posedge clk) begin
        if (reset || !enable) countdown<=0;
        else if (accept) countdown<=INTERVAL_TICKS-1;
        else if (tick && countdown!=0) countdown<=countdown-1'b1;
    end
endmodule
