`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 27.10.2026 18:15:44
// Design Name: 
// Module Name: defeat_screen
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module defeat_screen(
    input  [6:0] pixel_x,
    input  [5:0] pixel_y,

    output reg [15:0] pixel_data
);

    localparam RED   = 16'b11111_000000_00000;
    localparam WHITE = 16'b11111_111111_11111;

    localparam TEXT_X = 7'd21;
    localparam TEXT_Y = 6'd28;

    reg [4:0] glyph_row;
    reg [3:0] char_index;
    reg [2:0] char_column;
    reg [2:0] row;

    always @(*) begin
        pixel_data = RED;
        glyph_row = 5'b00000;
        char_index = 4'd0;
        char_column = 3'd0;
        row = 3'd0;

        // 9 character slots:
        // G A M E [space] O V E R
        // Each character is 5 pixels wide plus 1 spacing pixel
        if ((pixel_x >= TEXT_X) &&
            (pixel_x < TEXT_X + 7'd54) &&
            (pixel_y >= TEXT_Y) &&
            (pixel_y < TEXT_Y + 6'd7)) begin

            char_index  = (pixel_x - TEXT_X) / 6;
            char_column = (pixel_x - TEXT_X) % 6;
            row         = pixel_y - TEXT_Y;

            // Ignore the spacing column
            if (char_column < 5) begin

                case (char_index)

                    // G
                    4'd0: begin
                        case (row)
                            3'd0: glyph_row = 5'b01110;
                            3'd1: glyph_row = 5'b10001;
                            3'd2: glyph_row = 5'b10000;
                            3'd3: glyph_row = 5'b10111;
                            3'd4: glyph_row = 5'b10001;
                            3'd5: glyph_row = 5'b10001;
                            3'd6: glyph_row = 5'b01110;
                        endcase
                    end

                    // A
                    4'd1: begin
                        case (row)
                            3'd0: glyph_row = 5'b01110;
                            3'd1: glyph_row = 5'b10001;
                            3'd2: glyph_row = 5'b10001;
                            3'd3: glyph_row = 5'b11111;
                            3'd4: glyph_row = 5'b10001;
                            3'd5: glyph_row = 5'b10001;
                            3'd6: glyph_row = 5'b10001;
                        endcase
                    end

                    // M
                    4'd2: begin
                        case (row)
                            3'd0: glyph_row = 5'b10001;
                            3'd1: glyph_row = 5'b11011;
                            3'd2: glyph_row = 5'b10101;
                            3'd3: glyph_row = 5'b10101;
                            3'd4: glyph_row = 5'b10001;
                            3'd5: glyph_row = 5'b10001;
                            3'd6: glyph_row = 5'b10001;
                        endcase
                    end

                    // E
                    4'd3,
                    4'd7: begin
                        case (row)
                            3'd0: glyph_row = 5'b11111;
                            3'd1: glyph_row = 5'b10000;
                            3'd2: glyph_row = 5'b10000;
                            3'd3: glyph_row = 5'b11110;
                            3'd4: glyph_row = 5'b10000;
                            3'd5: glyph_row = 5'b10000;
                            3'd6: glyph_row = 5'b11111;
                        endcase
                    end

                    // O
                    4'd5: begin
                        case (row)
                            3'd0: glyph_row = 5'b01110;
                            3'd1: glyph_row = 5'b10001;
                            3'd2: glyph_row = 5'b10001;
                            3'd3: glyph_row = 5'b10001;
                            3'd4: glyph_row = 5'b10001;
                            3'd5: glyph_row = 5'b10001;
                            3'd6: glyph_row = 5'b01110;
                        endcase
                    end

                    // V
                    4'd6: begin
                        case (row)
                            3'd0: glyph_row = 5'b10001;
                            3'd1: glyph_row = 5'b10001;
                            3'd2: glyph_row = 5'b10001;
                            3'd3: glyph_row = 5'b10001;
                            3'd4: glyph_row = 5'b10001;
                            3'd5: glyph_row = 5'b01010;
                            3'd6: glyph_row = 5'b00100;
                        endcase
                    end

                    // R
                    4'd8: begin
                        case (row)
                            3'd0: glyph_row = 5'b11110;
                            3'd1: glyph_row = 5'b10001;
                            3'd2: glyph_row = 5'b10001;
                            3'd3: glyph_row = 5'b11110;
                            3'd4: glyph_row = 5'b10100;
                            3'd5: glyph_row = 5'b10010;
                            3'd6: glyph_row = 5'b10001;
                        endcase
                    end

                    default: glyph_row = 5'b00000;
                endcase

                if (glyph_row[4 - char_column])
                    pixel_data = WHITE;
            end
        end
    end

endmodule
