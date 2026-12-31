`timescale 1ns / 1ps

// One renderer for held pieces (side=8) and shop icons (side=3).
// tetris_block: 0 = white square cursor; 1..7 = cyan, blue, orange,
// yellow, green, purple, red. This is a different encoding from cell_state.
// rotation: 0,1,2,3 = 0,90,180,270 degrees clockwise.
// Each rotation is normalized to the upper-left of its bounding rectangle.
// shape_mask bit (row*4+column) represents one occupied cell in a 4x4 box.
// It is shared with the placement controller so drawing and collision agree.
// mouse_z is a signed wheel DELTA, valid once per mouse_event.
// next_rotation tells the controller what to store after a scroll packet.
// The geometry always uses the stored rotation input. Only held_geometry in
// the controller enables scroll processing; display/shop instances tie it off.

module block_renderer #(parameter integer side = 8)
                      (input [6:0] X, input [5:0] Y,
                       input [6:0] cursor_x, input [5:0] cursor_y,
                       input [2:0] tetris_block, input [1:0] rotation,
                       input [3:0] mouse_z,
                       input mouse_event, build_active,
                       output [1:0] next_rotation,
                       output reg cursor_pixel,
                       output reg [15:0] block_colour,
                       output reg [15:0] shape_mask);

    localparam White = 16'b11111_111111_11111;
    localparam cyan_block = 1, blue_block = 2, orange_block = 3,
              yellow_block = 4, green_block = 5,
              purple_block = 6, red_block = 7;

    wire [15:0] fill_colour;
    tetris_palette colours (.tetris_block(tetris_block),
                            .block_colour(fill_colour));

    // Modulo-4 addition handles both signs and multiple notches per packet.
    // +1 -> next clockwise orientation; -1 (4'b1111) -> anticlockwise.
    // Do not compare mouse_z with its previous value: consecutive scrolls
    // in the same direction can report exactly the same delta.
    assign next_rotation = (build_active && mouse_event && (tetris_block != 0)) ?
                           rotation + mouse_z[1:0] : rotation;

    // rotation: 0 = 0 degrees, 1 = 90, 2 = 180, 3 = 270 clockwise.
    always @ (*) begin
        shape_mask = 16'h0000;
        case (tetris_block)
            cyan_block : begin
                case (rotation)
                    2'd0, 2'd2 : shape_mask = 16'h000f;
                    2'd1, 2'd3 : shape_mask = 16'h1111;
                endcase
            end
            blue_block : begin
                case (rotation)
                    2'd0 : shape_mask = 16'h0071;
                    2'd1 : shape_mask = 16'h0113;
                    2'd2 : shape_mask = 16'h0047;
                    2'd3 : shape_mask = 16'h0322;
                endcase
            end
            orange_block : begin
                case (rotation)
                    2'd0 : shape_mask = 16'h0074;
                    2'd1 : shape_mask = 16'h0311;
                    2'd2 : shape_mask = 16'h0017;
                    2'd3 : shape_mask = 16'h0223;
                endcase
            end
            yellow_block : shape_mask = 16'h0033;  // O is unchanged.
            green_block : begin
                case (rotation)
                    2'd0, 2'd2 : shape_mask = 16'h0036;
                    2'd1, 2'd3 : shape_mask = 16'h0231;
                endcase
            end
            purple_block : begin
                case (rotation)
                    2'd0 : shape_mask = 16'h0072;
                    2'd1 : shape_mask = 16'h0131;
                    2'd2 : shape_mask = 16'h0027;
                    2'd3 : shape_mask = 16'h0232;
                endcase
            end
            red_block : begin
                case (rotation)
                    2'd0, 2'd2 : shape_mask = 16'h0063;
                    2'd1, 2'd3 : shape_mask = 16'h0132;
                endcase
            end
            default : shape_mask = 16'h0000;
        endcase
    end

    function occupied;
        input [15:0] mask;
        input integer col, row;
        begin
            occupied = 1'b0;
            if ((col >= 0) && (col < 4) && (row >= 0) && (row < 4))
                occupied = mask[row * 4 + col];
        end
    endfunction

    integer dx, dy, col, row, local_x, local_y;
    reg border;

    always @ (*) begin
        // Integer differences avoid unsigned wraparound at screen edges.
        dx = X;
        dx = dx - cursor_x;
        dy = Y;
        dy = dy - cursor_y;
        col = 0;
        row = 0;
        local_x = 0;
        local_y = 0;
        border = 1'b0;
        cursor_pixel = 1'b0;
        block_colour = fill_colour;

        if (tetris_block == 0) begin
            // Default white square, centred on the mouse position.
            cursor_pixel = (dx >= -1) && (dx <= 1) &&
                           (dy >= -1) && (dy <= 1);
            block_colour = White;
        end
        else if ((dx >= 0) && (dx < 4 * side) &&
                 (dy >= 0) && (dy < 4 * side)) begin
            col = dx / side;
            row = dy / side;
            local_x = dx % side;
            local_y = dy % side;
            cursor_pixel = occupied(shape_mask, col, row);

            // White outline around EVERY main square, including shared edges.
            // Shop icons use side=3 and are entirely their block colour.
            border = (local_x == 0) || (local_x == side - 1) ||
                     (local_y == 0) || (local_y == side - 1);
            block_colour = ((side != 3) && border) ? White : fill_colour;
        end
    end
endmodule
