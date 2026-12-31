`timescale 1ns / 1ps

module tetris_palette (input [2:0] tetris_block,
                       output reg [15:0] block_colour);

    parameter Black  = 16'b00000_000000_00000;
    parameter Cyan   = 16'b00000_111100_11110;
    parameter Blue   = 16'b00000_000000_11101;
    parameter Orange = 16'b11111_100100_00000;
    parameter Yellow = 16'b11101_111101_00000;
    parameter Green  = 16'b00000_111100_00000;
    parameter Purple = 16'b11110_000000_11111;
    parameter Red    = 16'b11101_000000_00000;

    always @ (*) begin
        case (tetris_block)
            3'd1 : block_colour = Cyan;
            3'd2 : block_colour = Blue;
            3'd3 : block_colour = Orange;
            3'd4 : block_colour = Yellow;
            3'd5 : block_colour = Green;
            3'd6 : block_colour = Purple;
            3'd7 : block_colour = Red;
            default : block_colour = Black;
        endcase
    end
endmodule
