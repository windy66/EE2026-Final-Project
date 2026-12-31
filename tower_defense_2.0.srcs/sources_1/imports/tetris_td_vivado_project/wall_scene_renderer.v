`timescale 1ns / 1ps

module wall_scene_renderer #(
    parameter integer BASE_CELL = 49,
    parameter integer TURRET_RANGE = 24
    )(input [6:0] X, input [5:0] Y,
     input [6:0] cursor_x, input [5:0] cursor_y,
     input build_active, input [3:0] selected_item,
     input spike_selected, input [175:0] spike_uses,
     input [1:0] held_rotation, input cursor_over_ui,
     input [263:0] grid_data, input [87:0] wall_map,
     input ripple_active, input [6:0] ripple_radius, ripple_x,
     input [5:0] ripple_y, input [2:0] ripple_block,
     output reg [15:0] oled_colour,
     output cursor_pixel, output [15:0] cursor_colour);

    wire in_board = X >= 8 && X < 96;
    wire [6:0] cell_idx;
    wire [2:0] cell_state = !in_board ? 3'd0 :
                           cell_idx == 0 ? 3'd2 :
                           cell_idx == BASE_CELL ? 3'd3 : 3'd0;
    wire [15:0] background_colour;
    grid_renderer grid_background(.x(X), .y(Y), .cell_state(cell_state),
        .cell_idx(cell_idx), .oled_colour(background_colour));
    wire [2:0] board_id = in_board ? grid_data[cell_idx*3 +: 3] : 3'd0;
    wire [15:0] board_colour;
    tetris_palette palette(.tetris_block(board_id), .block_colour(board_colour));
    wire cell_border = X[2:0] == 0 || X[2:0] == 7 ||
                       Y[2:0] == 0 || Y[2:0] == 7;
    wire placed_turret = in_board && wall_map[cell_idx] && board_id == 0;
    wire turret_detail = (X[2:0] >= 2 && X[2:0] <= 5 && Y[2:0] >= 2 && Y[2:0] <= 5) ||
                         (X[2:0] >= 4 && Y[2:0] == 3);

    wire [1:0] cell_spikes = in_board ? spike_uses[cell_idx * 2 +: 2] : 2'd0;
    wire spike_pattern = (Y[2:0] == 6 && X[2:0] >= 1 && X[2:0] <= 6) ||
                         (Y[2:0] == 5 && (X[2:0] == 2 || X[2:0] == 5)) ||
                         (Y[2:0] == 3 && ((cell_spikes >= 1 && X[2:0] == 2) ||
                                          (cell_spikes >= 2 && X[2:0] == 4) ||
                                          (cell_spikes == 3 && X[2:0] == 6)));

    wire ripple_pixel;
    wire [15:0] ripple_colour;
    
    wire show_tetris = build_active && !cursor_over_ui && selected_item >= 1 && selected_item <= 8;
    wire show_spike  = !cursor_over_ui && spike_selected;
    wire show_item   = show_tetris || show_spike;
    wire snap = show_item && cursor_x >= 8 && cursor_x < 96;
    wire [6:0] draw_x = snap ? {cursor_x[6:3], 3'b000} : cursor_x;
    wire [5:0] draw_y = snap ? {cursor_y[5:3], 3'b000} : cursor_y;
    wire turret_preview = show_tetris && selected_item == 8;
    
    integer range_dx, range_dy;
    integer abs_dx, abs_dy;
    integer max_dist, min_dist;
    integer approx_dist;
    reg range_pixel;
    
    ripple_renderer #(.RING_THICKNESS(3)) ripple
        (.X(X), .Y(Y), .ripple_active(ripple_active), .radius(ripple_radius),
         .origin_x(ripple_x), .origin_y(ripple_y), .ripple_block(ripple_block),
         .ripple_pixel(ripple_pixel), .ripple_colour(ripple_colour));
     

    
    
    wire normal_cursor_pixel;
    wire [15:0] normal_cursor_colour;
    // Translucent Effect
    wire turret_transparent_pixel = ((X[1] ^ Y[1]) == 1'b0);
    
    
    block_renderer #(.side(8)) cursor
        (.X(X), .Y(Y), .cursor_x(draw_x), .cursor_y(draw_y),
         .tetris_block(show_tetris && selected_item < 8 ? selected_item[2:0] : 3'd0),
         .rotation(held_rotation), .mouse_z(4'd0), .mouse_event(1'b0),
         .build_active(1'b0), .next_rotation(),
         .cursor_pixel(normal_cursor_pixel), .block_colour(normal_cursor_colour), .shape_mask());
         
    wire single_cell_cursor = X >= draw_x && {1'b0, X} < {1'b0, draw_x} + 8 &&
                              Y >= draw_y && {1'b0, Y} < {1'b0, draw_y} + 8;
    wire conflict = show_item && (!in_board || cell_idx == 0 || cell_idx == BASE_CELL ||
                    ((show_tetris && selected_item == 8) ? !wall_map[cell_idx] :
                     (wall_map[cell_idx] || cell_spikes != 0)));
    /*
    assign cursor_pixel = (show_spike || (show_tetris && selected_item == 8)) ?
                          single_cell_cursor : normal_cursor_pixel;
    assign cursor_colour = conflict ? 16'hF800 :
                           show_spike ? (cell_border ? 16'hFFFF : 16'b11111_011110_00000) :
                           (show_tetris && selected_item == 8) ? (cell_border ? 16'hFFFF : 16'h4E3F) :
                           normal_cursor_colour;
   */
    wire [6:0] preview_cell_idx = ((draw_y / 8) * 11) + ((draw_x - 8) / 8);
    wire preview_in_board = draw_x >= 8 && draw_x < 96 && draw_y < 64;
    
   always @(*) begin
        oled_colour = background_colour;
        
        range_pixel = 1'b0;
        // Calculate Signed distance
        range_dx = X;
        range_dx = range_dx - draw_x - 4;
        
        range_dy = Y;
        range_dy = range_dy - draw_y - 4;
        // Absolute Distance
        abs_dx = (range_dx < 0) ? -range_dx : range_dx;
        abs_dy = (range_dy < 0) ? -range_dy : range_dy;
        
        max_dist = (abs_dx > abs_dy) ? abs_dx : abs_dy;
        min_dist = (abs_dx < abs_dy) ? abs_dx : abs_dy;
        
        // Octagonal approximation to Euclidean distance:
        // max(|dx|,|dy|) + 0.5*min(|dx|,|dy|)
        approx_dist = max_dist + (min_dist >> 1);
        
        // Draw a thin circular range boundary
        if (turret_preview &&
            preview_in_board &&
            approx_dist >= TURRET_RANGE - 1 &&
            approx_dist <= TURRET_RANGE + 1) begin
            range_pixel = 1'b1;
        end
    
                  
        if (ripple_pixel && (!in_board || (cell_state == 0 && !wall_map[cell_idx])))
            oled_colour = ripple_colour;
        if (in_board && cell_spikes != 0 && spike_pattern)
            oled_colour = 16'b11111_011110_00000;
        if (in_board && board_id != 0)
            oled_colour = cell_border ? 16'hFFFF : board_colour;
        if (placed_turret)
            oled_colour = turret_detail ? 16'h4E3F : 16'h52AA;
        if (range_pixel)
            oled_colour = 16'hfcc0;
   end
    
   assign cursor_pixel = (conflict)? single_cell_cursor : 
                         (turret_preview)? (single_cell_cursor && (cell_border || turret_transparent_pixel)) : 
                         (show_spike)? single_cell_cursor : normal_cursor_pixel;
    
    
    assign cursor_colour = (conflict)? 16'hF800 :   // Solid red if invalid
                           (show_spike) ? (cell_border ? 16'hFFFF : 16'b11111_011110_00000): 
                           (turret_preview) ? (cell_border ? 16'hFFFF : 16'hFFFF): normal_cursor_colour;
endmodule