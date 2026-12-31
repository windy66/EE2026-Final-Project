`timescale 1ns / 1ps

module small_block_renderer (input [6:0] origin_x, input [5:0] origin_y,
                             input [6:0] X, input [5:0] Y, input [2:0] tetris_colour,
                             input [2:0] tetris_block,
                             output reg block_pixel, output reg [15:0] block_colour);
                             
    parameter Black = 16'b00000_000000_00000;
    parameter Cyan = 16'b00000_111100_11110;
    parameter Blue = 16'b00000_000000_11101;
    parameter Orange = 16'b11111_100100_00000;
    parameter Yellow = 16'b11101_111101_00000;
    parameter Green = 16'b00000_111100_00000;
    parameter Purple = 16'b11110_000000_11111;
    parameter Red = 16'b11101_000000_00000;
    parameter White = 16'b11111_111111_11111;
    parameter side = 2;
    
    wire col0 = (X >= origin_x) &&
                (X <  origin_x + side);
    
    wire col1 = (X >= origin_x + side) &&
                (X <  origin_x + 2 * side);
    
    wire col2 = (X >= origin_x + 2 * side) &&
                (X <  origin_x + 3 * side);
                
    wire col3 = (X >= origin_x + 3 * side) &&
                (X <  origin_x + 4 * side);
    
    // Two rows, each exactly 'side' pixels tall.
    wire row0 = (Y >= origin_y) &&
                (Y <  origin_y + side);
    
    wire row1 = (Y >= origin_y + side) &&
                (Y <  origin_y + 2 * side);
    
    // Cyan:
    // CCCC
    wire square_cyan = row1 && (col0 || col1 || col2 || col3);
    
    // Blue:
    // B..
    // BBB
    wire square_blue = (row0 && col0) || (row1 && (col0 || col1 || col2));
    
    // Orange:
    // ..O
    // OOO
    wire square_orange = (row0 && col2) || (row1 && (col0 || col1 || col2));
    
    // Yellow:
    // YY
    // YY
    wire square_yellow = (row0 || row1) && (col0 || col1);
    
    // Green:
    // .GG
    // GG.
    wire square_green = (row0 && (col1 || col2)) || (row1 && (col0 || col1));
    
    // Purple:
    // .P.
    // PPP
    wire square_purple = (row0 && col1) || (row1 && (col0 || col1 || col2));
    
    // Red:
    // RR.
    // .RR
    wire square_red = (row0 && (col0 || col1)) || (row1 && (col1 || col2)); 
    
    always @ (*) begin
        case (tetris_colour)
            0 : block_colour = Cyan;
            1 : block_colour = Blue;
            2 : block_colour = Orange;
            3 : block_colour = Yellow;
            4 : block_colour = Green;
            5 : block_colour = Purple;
            6 : block_colour = Red;
            default : block_colour = White;
        endcase
    end
    
    always @ (*) begin
        case (tetris_block)
            0 : block_pixel = square_cyan;
            1 : block_pixel = square_blue;
            2 : block_pixel = square_orange;
            3 : block_pixel = square_yellow;
            4 : block_pixel = square_green;
            5 : block_pixel = square_purple;
            6 : block_pixel = square_red;
            default: block_pixel = 0;
        endcase
    end
                             
endmodule

// A 7 x 7 turret icon, with its barrel pointing to the right.
// Kept beside the block renderer so Vivado uses the existing source entry.
// Draw turret_colour only when turret_pixel is high.
module turret_renderer(input [6:0] origin_x, input [5:0] origin_y,
                       input [6:0] X, input [5:0] Y,
                       output turret_pixel, output reg [15:0] turret_colour);

    // Rows are stored from top to bottom, with the leftmost pixel first.
    wire [48:0] turret_bitmap = 49'b0011000_0111111_0111111_0111100_0011000_0011000_1111110;
    wire [6:0] icon_column = X - origin_x;
    wire [5:0] icon_row = Y - origin_y;

    assign turret_pixel = X >= origin_x && Y >= origin_y &&
                          icon_column < 7 && icon_row < 7 &&
                          turret_bitmap[48 - icon_row * 7 - icon_column];

    always @(*) begin
        if (icon_row >= 4)
            turret_colour = 16'b10111_101110_10111; // Pedestal and base
        else if (icon_column >= 4)
            turret_colour = 16'b11111_111111_11111; // Barrel
        else
            turret_colour = 16'b01010_110001_11111; // Turret body
    end
endmodule
