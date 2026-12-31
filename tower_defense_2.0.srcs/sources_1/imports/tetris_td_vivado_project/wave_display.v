`timescale 1ns / 1ps
 
module wave_display(
    input basys_clock, input reset,
    input is_running, input game_state, input show_items,
    input [5:0] item_counts, 
    input coin_boost_active, input [1:0] boost_glow,
    input [3:0] selected_tetris,
    input [6:0] level_number,
    input [5:0] mode_seconds_left,
    input [3:0] base_health,
    input [6:0] mouse_x, input [6:0] mouse_y,
    input [12:0] my_pixel_index, 
    output reg [15:0] oled_colour,
    output reg [1:0] hovered_powerup = 0,
    output ui_pixel
);
    wire [6:0] x = my_pixel_index % 96;
    wire [6:0] y = my_pixel_index / 96;

    // =========================================================================
    // One-time onboarding popup when the very first build phase ends
    // =========================================================================
    reg prev_game_state = 1'b1;
    reg hint_shown_once = 1'b0;
    reg [28:0] hint_timer = 29'd0;
    wire hint_active = is_running && !game_state && (hint_timer != 0);

    always @(posedge basys_clock) begin
        if (reset || !is_running) begin
            prev_game_state <= 1'b1;
            hint_shown_once <= 1'b0;
            hint_timer      <= 29'd0;
        end
        else begin
            prev_game_state <= game_state;
            if (prev_game_state && !game_state && !hint_shown_once) begin
                hint_shown_once <= 1'b1;
                hint_timer      <= 29'd350_000_000; // 3.5 seconds at 100 MHz
            end
            else if (hint_timer != 0) begin
                if (game_state || mouse_x <= 7'd12)
                    hint_timer <= 29'd0;
                else
                    hint_timer <= hint_timer - 1'b1;
            end
        end 
    end

    localparam [6:0] HINT_L = 7'd11, HINT_R = 7'd85,
                     HINT_T = 7'd21, HINT_B = 7'd41;
    wire pixel_on_hint = hint_active &&
                         x >= HINT_L && x <= HINT_R &&
                         y >= HINT_T && y <= HINT_B;

    wire placing_item = (selected_tetris != 0);
    wire hide_top_hud = placing_item && (mouse_y <= 12);

    // Open the 0..12 items bar in wave mode when hovering on the left
    wire show_wave_items = !game_state && (show_items || mouse_x <= 7'd12);
    
    wire [6:0] side_bar_x_left = 0;
    wire [6:0] side_bar_x_right = 12;
    wire [6:0] side_bar_y_up = 0;
    wire [6:0] side_bar_y_down = 27;
    wire pixel_on_items = show_wave_items && x >= side_bar_x_left && x <= side_bar_x_right &&
                          y >= side_bar_y_up && y <= side_bar_y_down;
    // Show the 0..7 HP margin whenever the 0..12 items bar is closed
    wire shop_hp_margin = !show_wave_items && x < 8;
    wire badge = !hide_top_hud && x >= 72 && x <= 94 && y <= 8;
    wire boost_badge = coin_boost_active && !hide_top_hud && x >= 62 && x <= 70 && y <= 8;
    wire [6:0] boost_icon_column = x - 7'd64;
    wire [6:0] boost_icon_row = y - 7'd1;
    wire [34:0] boost_icon_bitmap = 35'b01110_10001_10101_10101_10101_10001_01110;
    wire boost_icon_pixel = boost_icon_column < 5 && boost_icon_row < 7 &&
                            boost_icon_bitmap[34 - boost_icon_row * 5 - boost_icon_column];
    reg [15:0] boost_colour;
    always @(*) begin
        case (boost_glow)
            0: boost_colour = 16'b10100_011100_00000;
            1: boost_colour = 16'b11100_100100_00000;
            2: boost_colour = 16'b11111_110100_00100;
            3: boost_colour = 16'b11111_111111_10000;
            default: boost_colour = 16'b11111_110100_01101;
        endcase
    end

    assign ui_pixel = is_running && (pixel_on_hint || pixel_on_items || shop_hp_margin || boost_badge || badge);

    always @(*) begin
        hovered_powerup = 0;
        if (is_running && show_wave_items &&
            mouse_x > side_bar_x_left && mouse_x < side_bar_x_right &&
            mouse_y > side_bar_y_up && mouse_y < side_bar_y_down &&
            (mouse_y - side_bar_y_up) % 9 != 0)
            hovered_powerup = (mouse_y - side_bar_y_up) / 9 + 1'b1;
    end

    wire [2:0] item_row = (y - side_bar_y_up) / 9;
    wire [6:0] item_row_y_up = side_bar_y_up + item_row * 7'd9;
    wire [1:0] item_count = item_row < 3 ? item_counts[item_row * 2 +: 2] : 2'd0;
    wire [6:0] icon_x_left = side_bar_x_left + 7'd1;
    wire [6:0] icon_y_up = item_row_y_up + 7'd1;
    wire [6:0] icon_column = x - icon_x_left;
    wire [6:0] icon_row = y - icon_y_up;
    reg [34:0] item_icon_bitmap;
    reg [15:0] item_icon_colour;
    always @(*) begin
        item_icon_bitmap = 0;
        item_icon_colour = 16'b11111_111111_11111;
        case (item_row)
            0: begin // Freeze
                item_icon_bitmap = 35'b00100_10101_01110_11111_01110_10101_00100;
                item_icon_colour = 16'b01010_111111_11111;
            end
            1: begin // Bomb
                item_icon_bitmap = 35'b00010_00100_01110_11111_11111_11111_01110;
                item_icon_colour = 16'b11111_001000_00100;
            end
            2: begin // Coin Boost
                item_icon_bitmap = 35'b01110_10001_10101_10101_10101_10001_01110;
                item_icon_colour = coin_boost_active ? boost_colour : 16'b11111_110100_01101;
            end
            default: begin
                item_icon_bitmap = 0;
                item_icon_colour = 16'b11111_111111_11111;
            end
        endcase
    end
    wire item_icon_pixel = icon_column < 5 && icon_row < 7 &&
                           item_icon_bitmap[34 - icon_row * 5 - icon_column];

    wire [6:0] count_x_left = side_bar_x_left + 7'd8;
    wire [6:0] count_y_up = item_row_y_up + 7'd2;

    wire [6:0] badge_letter = (x - 74) / 4;
    localparam [135:0] HINT_LINE_1 = "HOVER TO THE LEFT"; // 17 chars
    localparam [135:0] HINT_LINE_2 = "FOR POWER UPS !  "; // 15 chars + padding
    wire [6:0] hint_off_x1 = x - 7'd15;
    wire [4:0] hint_idx1   = hint_off_x1 / 4;
    wire [6:0] hint_off_x2 = x - 7'd19;
    wire [4:0] hint_idx2   = hint_off_x2 / 4;

    reg [7:0] character;
    reg [6:0] text_x;
    reg [6:0] text_y;
    always @(*) begin
        character = " ";
        text_x = 2;
        text_y = 2;
        if (pixel_on_hint) begin
            if (y >= 7'd25 && y < 7'd30 && x >= 7'd15 && hint_idx1 < 17) begin
                text_x    = 7'd15 + hint_idx1 * 4;
                text_y    = 7'd25;
                character = HINT_LINE_1[135 - hint_idx1 * 8 -: 8];
            end
            else if (y >= 7'd33 && y < 7'd38 && x >= 7'd19 && hint_idx2 < 15) begin
                text_x    = 7'd19 + hint_idx2 * 4;
                text_y    = 7'd33;
                character = HINT_LINE_2[135 - hint_idx2 * 8 -: 8];
            end
        end else if (pixel_on_items) begin
            character = "0" + item_count;
            text_x = count_x_left;
            text_y = count_y_up;
        end else if (shop_hp_margin) begin
            if (y < 8) character = "H";
            else if (y < 15) begin character = "P"; text_y = 9; end
            else begin character = "0" + base_health; text_y = 17; end
        end else if (badge) begin
            text_x = 74 + badge_letter * 4;
            text_y = 2;
            case (badge_letter)
                0: character = game_state ? "S" : "L";
                1: character = game_state ? " " : "V";
                3: character = "0" + (game_state ? mode_seconds_left / 10 : level_number / 10);
                4: character = "0" + (game_state ? mode_seconds_left % 10 : level_number % 10);
                default: character = " ";
            endcase
        end
    end

    wire [6:0] text_column = x - text_x;
    wire [6:0] text_row = y - text_y;
    reg [14:0] bitmap;
    always @(*) begin
        case (character)
            "E": bitmap = 15'b111_100_110_100_111;
            "F": bitmap = 15'b111_100_110_100_100;
            "H": bitmap = 15'b101_101_111_101_101;
            "I": bitmap = 15'b111_010_010_010_111;
            "L": bitmap = 15'b100_100_100_100_111;
            "O": bitmap = 15'b111_101_101_101_111;
            "P": bitmap = 15'b111_101_111_100_100;
            "R": bitmap = 15'b110_101_110_101_101;
            "S": bitmap = 15'b111_100_111_001_111;
            "T": bitmap = 15'b111_010_010_010_010;
            "U": bitmap = 15'b101_101_101_101_111;
            "V": bitmap = 15'b101_101_101_101_010;
            "W": bitmap = 15'b101_101_111_111_101;
            "!": bitmap = 15'b010_010_010_000_010;
            "0": bitmap = 15'b111_101_101_101_111;
            "1": bitmap = 15'b010_110_010_010_111;
            "2": bitmap = 15'b111_001_111_100_111;
            "3": bitmap = 15'b111_001_111_001_111;
            "4": bitmap = 15'b101_101_111_001_001;
            "5": bitmap = 15'b111_100_111_001_111;
            "6": bitmap = 15'b111_100_111_101_111;
            "7": bitmap = 15'b111_001_010_010_010;
            "8": bitmap = 15'b111_101_111_101_111;
            "9": bitmap = 15'b111_101_111_001_111;
            default: bitmap = 15'd0;
        endcase
    end
    wire glyph_pixel = text_column < 3 && text_row < 5 && bitmap[14 - text_row * 3 - text_column];

    always @(*) begin
        oled_colour = 16'b00010_000100_00011;
        if (pixel_on_hint) begin
            if (x == HINT_L || x == HINT_R || y == HINT_T || y == HINT_B)
                oled_colour = 16'h567F; // Electric Cyan Border
            else if (glyph_pixel)
                oled_colour = (y >= 7'd33) ? 16'hFEA0 : 16'hFFFF; // White Line 1, Gold Line 2
            else
                oled_colour = 16'h0863; // Deep Midnight Navy Fill
        end
        else if (pixel_on_items) begin
            if (x == side_bar_x_left || x == side_bar_x_right || (y - side_bar_y_up) % 9 == 0)
                oled_colour = 16'b00000_000000_00000;
            else if (item_icon_pixel)
                oled_colour = item_count != 0 || (item_row == 2 && coin_boost_active) ?
                              item_icon_colour : 16'b10111_101110_10111;
            else if (glyph_pixel)
                oled_colour = 16'b11111_111111_11111;
            else
                oled_colour = 16'b01000_010000_01000;
        end
        else if (shop_hp_margin) begin
            if (x == 7)
                oled_colour = 16'b00000_000000_00000;
            else if (glyph_pixel)
                oled_colour = base_health <= 2 ? 16'b11111_000000_00000 : 16'b11111_111111_11111;
            else if (x >= 2 && x <= 4 && y >= 28 && y < 56 &&
                     ((55 - y) / 4) < base_health && y % 4 != 0)
                oled_colour = base_health <= 2 ? 16'b11111_000000_00000 : 16'b00000_111111_00000;
        end
        else if (boost_badge) begin
            if (x == 62 || x == 70 || y == 0 || y == 8)
                oled_colour = boost_colour;
            else if (boost_icon_pixel)
                oled_colour = boost_colour;
            else
                oled_colour = 16'b01000_010000_01000;
        end
        else if (badge) begin
            if (x == 72 || x == 94 || y == 0 || y == 8)
                oled_colour = 16'b01001_110001_11111;
            else if (glyph_pixel)
                oled_colour = (!game_state && badge_letter >= 3) ? 16'b01010_110001_11111 : 16'b11111_111111_11111;
            else
                oled_colour = 16'b01000_010000_01000;
        end
    end

endmodule