`timescale 1ns / 1ps

// Draw an expanding circular ring in the placed block's original fill colour.
// Use the frame-snapshotted animation state, so the circle cannot tear midway
// through a frame. No square root is needed: compare squared distances.
module ripple_renderer #(parameter integer RING_THICKNESS = 3)
                       (input [6:0] X, input [5:0] Y,
                        input ripple_active,
                        input [6:0] radius, origin_x,
                        input [5:0] origin_y,
                        input [2:0] ripple_block,
                        output ripple_pixel,
                        output [15:0] ripple_colour);

    wire [6:0] dx = (X >= origin_x) ? X - origin_x : origin_x - X;
    wire [5:0] dy = (Y >= origin_y) ? Y - origin_y : origin_y - Y;
    wire [13:0] dx_squared = dx * dx;
    wire [11:0] dy_squared = dy * dy;
    wire [14:0] distance_squared = {1'b0, dx_squared} + {3'b000, dy_squared};

    wire [6:0] inner_radius = (radius > RING_THICKNESS) ?
                              radius - RING_THICKNESS : 7'd0;
    wire [13:0] outer_squared = radius * radius;
    wire [13:0] inner_squared = inner_radius * inner_radius;

    assign ripple_pixel = ripple_active && (ripple_block != 0) &&
                          (distance_squared <= {1'b0, outer_squared}) &&
                          (distance_squared >= {1'b0, inner_squared});

    tetris_palette ripple_palette (.tetris_block(ripple_block),
                                    .block_colour(ripple_colour));
endmodule
