`timescale 1ns / 1ps

// One expanding circular ripple. A new launch replaces any previous ripple.
// Defaults: grow 2 pixels at 60 updates/second, ending after about one second.
// MAX_RADIUS=120 moves the 3-pixel ring past every corner of a 96x64 screen.
// This animation may finish after build_active goes low.
// Parameters: CLOCK_HZ/RIPPLE_HZ/STEP_PIXELS >= 1; MAX_RADIUS <= 127.
module ripple_controller #(parameter integer CLOCK_HZ = 100_000_000,
                           parameter integer RIPPLE_HZ = 60,
                           parameter integer STEP_PIXELS = 2,
                           parameter integer MAX_RADIUS = 120)
                         (input basys_clock, reset, clear, start,
                          input [6:0] start_x, input [5:0] start_y,
                          input [2:0] start_block,
                          output reg ripple_active,
                          output reg [6:0] radius, origin_x,
                          output reg [5:0] origin_y,
                          output reg [2:0] ripple_block);

    // Local constant function keeps this source compatible with Verilog-2001.
    function integer clog2;
        input integer value;
        integer v;
        begin
            v = value - 1;
            clog2 = 0;
            while (v > 0) begin
                clog2 = clog2 + 1;
                v = v >> 1;
            end
        end
    endfunction

    localparam integer STEP_CYCLES = (CLOCK_HZ / RIPPLE_HZ < 1) ?
                                     1 : CLOCK_HZ / RIPPLE_HZ;
    localparam integer COUNT_BITS = (STEP_CYCLES <= 1) ? 1 : clog2(STEP_CYCLES);
    reg [COUNT_BITS-1:0] step_count;

    always @ (posedge basys_clock) begin
        if (reset || clear) begin
            step_count <= 0;
            ripple_active <= 0;
            radius <= 0;
            origin_x <= 0;
            origin_y <= 0;
            ripple_block <= 0;
        end
        else if (start && (start_block != 0)) begin
            step_count <= 0;
            ripple_active <= 1;
            radius <= 0;
            origin_x <= start_x;
            origin_y <= start_y;
            ripple_block <= start_block;
        end
        else if (ripple_active) begin
            if (step_count == STEP_CYCLES - 1) begin
                step_count <= 0;
                if (radius >= MAX_RADIUS) begin
                    ripple_active <= 0;
                end
                else if (radius + STEP_PIXELS > MAX_RADIUS) begin
                    radius <= MAX_RADIUS;
                end
                else begin
                    radius <= radius + STEP_PIXELS;
                end
            end
            else begin
                step_count <= step_count + 1'b1;
            end
        end
    end
endmodule
