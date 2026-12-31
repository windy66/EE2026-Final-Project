`timescale 1ns / 1ps

// Proposed replacement for the missing 11x8 background renderer.
// Encoding: 0 empty, 1 wall, 2 spawn, 3 base, 4 visited, 5 path.
module grid_renderer(input [6:0] x, input [5:0] y,
                     input [2:0] cell_state,
                     output [6:0] cell_idx,
                     output reg [15:0] oled_colour);
                     
    wire inside_board = x >= 8 && x < 96;
    assign cell_idx = inside_board ? (y/8)*11 + (x-8)/8 : 7'd0;
    wire border = x[2:0] == 0 || y[2:0] == 0;
    always @(*) begin
        oled_colour = 16'h0841;
        if (inside_board) begin
            case (cell_state)
                3'd2: oled_colour = 16'h03E0;
                3'd3: oled_colour = 16'h8010;
                3'd4: oled_colour = 16'h18C6;
                3'd5: oled_colour = 16'h2104;
                default: oled_colour = border ? 16'h4800 : 16'h0000; //4800 - 1082
            endcase
        end
    end
endmodule
