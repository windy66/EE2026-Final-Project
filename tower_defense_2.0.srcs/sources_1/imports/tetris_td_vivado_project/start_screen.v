`timescale 1ns / 1ps

module start_screen(input basys_clock, input reset, input BTNC, input BTNL, input BTNR, input restart_game,
                    input [6:0] mouse_x, input [6:0] mouse_y, input mouse_click,
                    input [12:0] my_pixel_index, output reg [15:0] oled_colour = 16'b00000_000000_00000,
                    output reg is_running = 0, output reg [1:0] difficulty_mode = 0);
    // INTEGRATION: menu state uses basys_clock; pixels are combinational.
    // The selected difficulty is now exported to the top-level game.
    wire [6:0] x;
    wire [6:0] y;
    assign x = my_pixel_index % 96;
    assign y = my_pixel_index / 96;
    
    wire [6:0] start_x_left = 24;
    wire [6:0] start_x_right = 71;
    wire [6:0] start_y_left = 37;
    wire [6:0] start_y_right = 51;
    
    wire [6:0] easy_x_left = 4;
    wire [6:0] easy_x_right = 31;
    wire [6:0] easy_y_left = 21;
    wire [6:0] easy_y_right = 51;
    
    wire [6:0] medium_x_left = 34;
    wire [6:0] medium_x_right = 61;
    wire [6:0] medium_y_left = 21;
    wire [6:0] medium_y_right = 51;
    
    wire [6:0] hard_x_left = 64;
    wire [6:0] hard_x_right = 91;
    wire [6:0] hard_y_left = 21;
    wire [6:0] hard_y_right = 51;

    localparam [15:0] BACKGROUND = 16'b00001_000100_00011, PANEL = 16'b00010_001000_00110, INK = 16'b11110_111101_11111;
    localparam [15:0] MUTED = 16'b10001_100110_10110, OUTLINE = 16'b00110_010001_01011, WHITE = 16'b11111_111111_11111;
    localparam [15:0] CYAN = 16'b01010_110001_11111, GREEN = 16'b01101_110111_10011, YELLOW = 16'b11111_110100_01101, RED = 16'b11111_011110_10001;

    reg has_started = 0; // Has start been pressed yet
    reg [1:0] highlighted_difficulty = 1; // Pending choice; BTNC confirms it
    reg keyboard_navigation_active = 0;
    reg menu_buttons_ready = 1;
    reg [6:0] previous_mouse_x = 0, previous_mouse_y = 0;

    localparam [3:0] TXT_NONE = 0, TXT_TOWER = 1, TXT_DEFENCE = 2, TXT_START = 3;
    localparam [3:0] TXT_CLICK_START = 4, TXT_DIFFICULTY = 5, TXT_EASY = 6;
    localparam [3:0] TXT_MED = 7, TXT_HARD = 8, TXT_SELECT_MODE = 9;
    reg [3:0] text_id;
    reg [6:0] text_left, text_top;
    reg [15:0] text_colour;
    reg [7:0] letter;
    reg [34:0] letter_bitmap;

    // Step 1: choose which word contains the current OLED pixel.
    // Defaults are assigned first so these combinational blocks do not infer latches.
    always @(*) begin
        text_id = TXT_NONE;
        text_left = 0;
        text_top = 0;
        text_colour = INK;
        if (!has_started) begin
            if (x >= 33 && x <= 61 && y >= 13 && y <= 19) begin
                text_id = TXT_TOWER; text_left = 33; text_top = 13; text_colour = CYAN;
            end
            else if (x >= 27 && x <= 67 && y >= 23 && y <= 29) begin
                text_id = TXT_DEFENCE; text_left = 27; text_top = 23;
            end
            else if (x >= 33 && x <= 61 && y >= 41 && y <= 47) begin
                text_id = TXT_START; text_left = 33; text_top = 41;
            end
            else if (x >= 15 && x <= 79 && y >= 56 && y <= 62) begin
                text_id = TXT_CLICK_START; text_left = 15; text_top = 56; text_colour = MUTED;
            end
        end
        else begin
            if (x >= 18 && x <= 76 && y >= 5 && y <= 11) begin
                text_id = TXT_DIFFICULTY; text_left = 18; text_top = 5;
            end
            else if (x >= easy_x_left + 7'd2 && x <= easy_x_left + 7'd24 &&
                     y >= easy_y_left + 7'd8 && y <= easy_y_left + 7'd14) begin
                text_id = TXT_EASY; text_left = easy_x_left + 7'd2; text_top = easy_y_left + 7'd8;
            end
            else if (x >= medium_x_left + 7'd5 && x <= medium_x_left + 7'd21 &&
                     y >= medium_y_left + 7'd8 && y <= medium_y_left + 7'd14) begin
                text_id = TXT_MED; text_left = medium_x_left + 7'd5; text_top = medium_y_left + 7'd8;
            end
            else if (x >= hard_x_left + 7'd2 && x <= hard_x_left + 7'd24 &&
                     y >= hard_y_left + 7'd8 && y <= hard_y_left + 7'd14) begin
                text_id = TXT_HARD; text_left = hard_x_left + 7'd2; text_top = hard_y_left + 7'd8;
            end
            else if (x >= 15 && x <= 79 && y >= 56 && y <= 62) begin
                text_id = TXT_SELECT_MODE; text_left = 15; text_top = 56; text_colour = MUTED;
            end
        end
    end

    // Each letter occupies six columns: five bitmap pixels and one blank gap.
    wire [6:0] text_offset_x = x - text_left;
    wire [3:0] letter_number = text_offset_x / 7'd6;
    wire [2:0] letter_column = text_offset_x % 7'd6;
    wire [2:0] letter_row = y - text_top;

    // Step 2: select the letter at that position in the word.
    // For example, letter 0 of TOWER is T, letter 1 is O, and so on.
    always @(*) begin
        letter = " ";
        case (text_id)
            TXT_TOWER: case (letter_number)
                0: letter = "T"; 1: letter = "O"; 2: letter = "W";
                3: letter = "E"; 4: letter = "R";
                default: letter = " ";
            endcase
            TXT_DEFENCE: case (letter_number)
                0: letter = "D"; 1: letter = "E"; 2: letter = "F";
                3: letter = "E"; 4: letter = "N"; 5: letter = "C"; 6: letter = "E";
                default: letter = " ";
            endcase
            TXT_START: case (letter_number)
                0: letter = "S"; 1: letter = "T"; 2: letter = "A";
                3: letter = "R"; 4: letter = "T";
                default: letter = " ";
            endcase
            TXT_CLICK_START: case (letter_number)
                0: letter = "C"; 1: letter = "L"; 2: letter = "I";
                3: letter = "C"; 4: letter = "K"; 5: letter = " ";
                6: letter = "S"; 7: letter = "T"; 8: letter = "A";
                9: letter = "R"; 10: letter = "T";
                default: letter = " ";
            endcase
            TXT_DIFFICULTY: case (letter_number)
                0: letter = "D"; 1: letter = "I"; 2: letter = "F";
                3: letter = "F"; 4: letter = "I"; 5: letter = "C";
                6: letter = "U"; 7: letter = "L"; 8: letter = "T"; 9: letter = "Y";
                default: letter = " ";
            endcase
            TXT_EASY: case (letter_number)
                0: letter = "E"; 1: letter = "A"; 2: letter = "S"; 3: letter = "Y";
                default: letter = " ";
            endcase
            TXT_MED: case (letter_number)
                0: letter = "M"; 1: letter = "E"; 2: letter = "D";
                default: letter = " ";
            endcase
            TXT_HARD: case (letter_number)
                0: letter = "H"; 1: letter = "A"; 2: letter = "R"; 3: letter = "D";
                default: letter = " ";
            endcase
            TXT_SELECT_MODE: case (letter_number)
                0: letter = "S"; 1: letter = "E"; 2: letter = "L";
                3: letter = "E"; 4: letter = "C"; 5: letter = "T";
                6: letter = " "; 7: letter = "M"; 8: letter = "O";
                9: letter = "D"; 10: letter = "E";
                default: letter = " ";
            endcase
            default: letter = " ";
        endcase
    end

    // Step 3: look up seven rows of five pixels for the selected letter.
    // A 1 draws a text pixel; a 0 leaves the background visible.
    always @(*) begin
        case (letter)
            "A": letter_bitmap = 35'b01110_10001_10001_11111_10001_10001_10001;
            "C": letter_bitmap = 35'b01111_10000_10000_10000_10000_10000_01111;
            "D": letter_bitmap = 35'b11110_10001_10001_10001_10001_10001_11110;
            "E": letter_bitmap = 35'b11111_10000_10000_11110_10000_10000_11111;
            "F": letter_bitmap = 35'b11111_10000_10000_11110_10000_10000_10000;
            "H": letter_bitmap = 35'b10001_10001_10001_11111_10001_10001_10001;
            "I": letter_bitmap = 35'b11111_00100_00100_00100_00100_00100_11111;
            "K": letter_bitmap = 35'b10001_10010_10100_11000_10100_10010_10001;
            "L": letter_bitmap = 35'b10000_10000_10000_10000_10000_10000_11111;
            "M": letter_bitmap = 35'b10001_11011_10101_10101_10001_10001_10001;
            "N": letter_bitmap = 35'b10001_11001_10101_10011_10001_10001_10001;
            "O": letter_bitmap = 35'b01110_10001_10001_10001_10001_10001_01110;
            "R": letter_bitmap = 35'b11110_10001_10001_11110_10100_10010_10001;
            "S": letter_bitmap = 35'b01111_10000_10000_01110_00001_00001_11110;
            "T": letter_bitmap = 35'b11111_00100_00100_00100_00100_00100_00100;
            "U": letter_bitmap = 35'b10001_10001_10001_10001_10001_10001_01110;
            "W": letter_bitmap = 35'b10001_10001_10001_10101_10101_11011_10001;
            "Y": letter_bitmap = 35'b10001_10001_01010_00100_00100_00100_00100;
            default: letter_bitmap = 35'd0;
        endcase
    end

    // Bit 34 is the top-left pixel. Moving down one row skips five bits.
    wire text_pixel_on = text_id != TXT_NONE && letter_column < 5 &&
                         letter_bitmap[34 - letter_row * 5 - letter_column];
    
    reg BTNC_meta = 0;
    reg BTNC_sync = 0;
    reg BTNC_previous = 0;
    reg BTNL_meta = 0, BTNL_sync = 0, BTNL_debounced = 0, BTNL_previous = 0;
    reg BTNR_meta = 0, BTNR_sync = 0, BTNR_debounced = 0, BTNR_previous = 0;
    reg [3:0] BTNL_debounce_count = 0, BTNR_debounce_count = 0;
    reg [16:0] button_sample_count = 0;
    wire button_sample_tick = button_sample_count == 17'd99_999;
    wire button_press = button_sample_tick && BTNC_sync && !BTNC_previous;
    wire left_press = BTNL_debounced && !BTNL_previous;
    wire right_press = BTNR_debounced && !BTNR_previous;
    wire mouse_moved = mouse_x != previous_mouse_x || mouse_y != previous_mouse_y;

    wire mouse_on_start = mouse_x >= start_x_left && mouse_x <= start_x_right &&
                          mouse_y >= start_y_left && mouse_y <= start_y_right;
    wire mouse_on_easy = mouse_x >= easy_x_left && mouse_x <= easy_x_right &&
                         mouse_y >= easy_y_left && mouse_y <= easy_y_right;
    wire mouse_on_medium = mouse_x >= medium_x_left && mouse_x <= medium_x_right &&
                           mouse_y >= medium_y_left && mouse_y <= medium_y_right;
    wire mouse_on_hard = mouse_x >= hard_x_left && mouse_x <= hard_x_right &&
                         mouse_y >= hard_y_left && mouse_y <= hard_y_right;
    
    // Synchronise the physical buttons. Require 10 stable 1 ms samples for
    // left/right, then generate one navigation pulse per press (no held repeat).
    always @(posedge basys_clock) begin
        BTNC_meta <= BTNC;
        BTNC_sync <= BTNC_meta;
        BTNL_meta <= BTNL;
        BTNL_sync <= BTNL_meta;
        BTNR_meta <= BTNR;
        BTNR_sync <= BTNR_meta;
        BTNL_previous <= BTNL_debounced;
        BTNR_previous <= BTNR_debounced;
        if (reset || restart_game) begin
            button_sample_count <= 0;
            BTNC_previous <= BTNC_sync;
        end
        else if (button_sample_tick) begin
            button_sample_count <= 0;
            BTNC_previous <= BTNC_sync;
            if (BTNL_sync == BTNL_debounced) begin
                BTNL_debounce_count <= 0;
            end
            else if (BTNL_debounce_count == 4'd9) begin
                BTNL_debounced <= BTNL_sync;
                BTNL_debounce_count <= 0;
            end
            else
                BTNL_debounce_count <= BTNL_debounce_count + 1'b1;

            if (BTNR_sync == BTNR_debounced)
                BTNR_debounce_count <= 0;
            else if (BTNR_debounce_count == 4'd9) begin
                BTNR_debounced <= BTNR_sync;
                BTNR_debounce_count <= 0;
            end
            else
                BTNR_debounce_count <= BTNR_debounce_count + 1'b1;
        end
        else begin
            button_sample_count <= button_sample_count + 1'b1;
        end
    end
    
    // Handle the one-cycle mouse pulse on the same 100 MHz clock.
    // Left/right change only the pending highlight. BTNC confirms it.
    always @(posedge basys_clock) begin
        previous_mouse_x <= mouse_x;
        previous_mouse_y <= mouse_y;
        if (reset || restart_game) begin
            is_running <= 0;
            has_started <= !reset;
            difficulty_mode <= 0;
            highlighted_difficulty <= 1;
            keyboard_navigation_active <= 0;
            menu_buttons_ready <= 0;
        end
        else if (!is_running) begin
            // A held physical button must be released before it can operate
            // the menu again after restarting. Mouse clicks remain available.
            if (button_sample_tick && !BTNC_sync && !BTNL_sync && !BTNR_sync &&
                !BTNL_debounced && !BTNR_debounced)
                menu_buttons_ready <= 1;
            // A stationary mouse must not override button navigation.
            // Moving the mouse returns highlighting to the hovered card.
            if (has_started) begin
                if (mouse_moved) begin
                    keyboard_navigation_active <= 0;
                end
                if (!keyboard_navigation_active || mouse_moved) begin
                    if (mouse_on_easy) begin
                        highlighted_difficulty <= 1;
                    end
                    else if (mouse_on_medium) begin
                        highlighted_difficulty <= 2;
                    end
                    else if (mouse_on_hard) begin
                        highlighted_difficulty <= 3;
                    end
                end
            end
            if (button_press && menu_buttons_ready) begin
                if (!has_started) begin
                    has_started <= 1;
                end
                else begin
                    difficulty_mode <= highlighted_difficulty;
                    is_running <= 1;
                end
            end
            else if (mouse_click) begin
                if (!has_started && mouse_on_start) begin
                    has_started <= 1;
                end
                else if (has_started && (mouse_on_easy || mouse_on_medium || mouse_on_hard)) begin
                    difficulty_mode <= mouse_on_easy ? 2'd1 : (mouse_on_medium ? 2'd2 : 2'd3);
                    is_running <= 1;
                end
            end
            else if (has_started && menu_buttons_ready && left_press && !right_press) begin
                keyboard_navigation_active <= 1;
                if (highlighted_difficulty == 1) begin
                    highlighted_difficulty <= 3;
                end
                else begin
                    highlighted_difficulty <= highlighted_difficulty - 1'b1;
                end
            end
            else if (has_started && menu_buttons_ready && right_press && !left_press) begin
                keyboard_navigation_active <= 1;
                if (highlighted_difficulty == 3) begin
                    highlighted_difficulty <= 1;
                end
                else begin
                    highlighted_difficulty <= highlighted_difficulty + 1'b1;
                end
            end
        end
    end

    // Share the same wire bounds between rendering, hover, and click detection.
    wire pixel_on_start = x >= start_x_left && x <= start_x_right &&
                          y >= start_y_left && y <= start_y_right;
    wire pixel_on_easy = x >= easy_x_left && x <= easy_x_right && 
                         y >= easy_y_left && y <= easy_y_right;
    wire pixel_on_medium = x >= medium_x_left && x <= medium_x_right &&
                           y >= medium_y_left && y <= medium_y_right;
    wire pixel_on_hard = x >= hard_x_left && x <= hard_x_right &&
                         y >= hard_y_left && y <= hard_y_right;
    wire [6:0] card_left = pixel_on_easy ? easy_x_left : (pixel_on_medium ? medium_x_left : hard_x_left);
    wire [6:0] card_right = pixel_on_easy ? easy_x_right : (pixel_on_medium ? medium_x_right : hard_x_right);
    wire [6:0] card_top = pixel_on_easy ? easy_y_left : (pixel_on_medium ? medium_y_left : hard_y_left);
    wire [6:0] card_bottom = pixel_on_easy ? easy_y_right : (pixel_on_medium ? medium_y_right : hard_y_right);
    wire [15:0] card_colour = pixel_on_easy ? GREEN : (pixel_on_medium ? YELLOW : RED);
    wire card_hovered = pixel_on_easy ? mouse_on_easy : (pixel_on_medium ? mouse_on_medium : mouse_on_hard);
    wire card_focused = (pixel_on_easy && highlighted_difficulty == 1) ||
                        (pixel_on_medium && highlighted_difficulty == 2) ||
                        (pixel_on_hard && highlighted_difficulty == 3);
    wire card_highlighted = (keyboard_navigation_active ||
                            !(mouse_on_easy || mouse_on_medium || mouse_on_hard)) ? card_focused : card_hovered;
    wire [6:0] pip_left = card_left + (pixel_on_easy ? 7'd12 : (pixel_on_medium ? 7'd9 : 7'd6));
    wire card_pip = y >= card_top + 7'd21 && y <= card_top + 7'd24 &&
                  ((x >= pip_left && x <= pip_left + 7'd3) ||
                  (!pixel_on_easy && x >= pip_left + 7'd5 && x <= pip_left + 7'd8) ||
                   (pixel_on_hard && x >= pip_left + 7'd10 && x <= pip_left + 7'd13));

    // RGB565 pixel renderer. The 2 x 2 cursor is overlaid by My_Top_Module.
    always @(*) begin
        oled_colour = BACKGROUND;
        if (!is_running && !has_started) begin
            if (text_pixel_on) begin
                oled_colour = text_colour;
            end
            else if (pixel_on_start) begin
                if (x == start_x_left || x == start_x_right || y == start_y_left || y == start_y_right) begin
                    oled_colour = mouse_on_start ? WHITE : CYAN;
                end
                else
                    oled_colour = PANEL;
            end
            // Two decorative T tetrominoes, with one-pixel gaps between blocks.
            else if (((x >= 9 && x <= 11) && (y >= 5 && y <= 7)) ||
                     ((y >= 9 && y <= 11) && ((x >= 5 && x <= 7) ||
                      (x >= 9 && x <= 11) || (x >= 13 && x <= 15)))) begin
                oled_colour = GREEN;
            end
            else if (((x >= 83 && x <= 85) && (y >= 5 && y <= 7)) ||
                     ((y >= 9 && y <= 11) && ((x >= 79 && x <= 81) ||
                      (x >= 83 && x <= 85) || (x >= 87 && x <= 89)))) begin
                oled_colour = RED;
            end
            else if (((y >= 49 && y <= 52) && ((x >= 5 && x <= 8) || (x >= 10 && x <= 13))) ||
                     ((x >= 10 && x <= 13) && (y >= 54 && y <= 57))) begin
                oled_colour = CYAN;
            end
            else if (((y >= 49 && y <= 52) && ((x >= 84 && x <= 87) || (x >= 89 && x <= 92))) ||
                     ((x >= 84 && x <= 87) && (y >= 54 && y <= 57))) begin
                oled_colour = YELLOW;
            end
        end
        else if (!is_running && has_started) begin
            if (text_pixel_on) begin
                oled_colour = text_colour;
            end
            else if (y == 16 && x >= 5 && x <= 90) begin
                oled_colour = OUTLINE;
            end
            else if (pixel_on_easy || pixel_on_medium || pixel_on_hard) begin
                if (x == card_left || x == card_right || y == card_top || y == card_bottom) begin
                    oled_colour = card_highlighted ? WHITE : OUTLINE;
                end
                else if ((x >= card_left + 7'd2 && x <= card_right - 7'd2 &&
                          y >= card_top + 7'd2 && y <= card_top + 7'd3) || card_pip) begin
                    oled_colour = card_colour;
                end
                else begin
                    oled_colour = PANEL;
                end
            end
        end
    end
endmodule
