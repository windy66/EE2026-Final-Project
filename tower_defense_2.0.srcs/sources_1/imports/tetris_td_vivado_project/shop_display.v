`timescale 1ns / 1ps

module shop_display #(parameter [23:0] BLINK_HALF_PERIOD = 24'd15_000_000)
                   (input basys_clock, input reset, input is_running, input game_state,
                    input sw_items_panel,
                    input [6:0] mouse_x,
                    input [6:0] mouse_y,
                    input mouse_left,
                    input mouse_click,
                    input menu_left_press,
                    input menu_right_press,
                    input [13:0] coin_balance, input [41:0] shop_prices, input coin_alert_toggle,
                    input [111:0] tetris_prices, input [15:0] tetris_counts,
                    input purchase_ack, input [5:0] item_counts, input [3:0] selected_tetris,
                    input coin_boost_active, input [1:0] boost_glow,
                    output reg purchase_request = 0, output reg [3:0] purchase_item = 0,
                    output reg select_owned = 0, output reg purchase_is_tetris = 0,
                    input [12:0] my_pixel_index, output reg [15:0] oled_colour = 16'b10100_101000_10100,
                    output reg [7:0] SEG, output reg [3:0] AN,
                    input menu_confirmation_active,
                    input tutorial_close_shop,
                    output shop_is_open,
                    output reg return_to_wave = 0, output menu_request,
                    output reg [1:0] hovered_powerup = 0, output [3:0] hovered_tetris,
                    output shop_pixel, output mouse_over_ui);

    reg [14:0] scan_count = 0;
    reg [1:0] active_digit = 0;
    reg [3:0] decimal_digit;
    reg shop_open = 0;
    assign shop_is_open = shop_open;
    always @(posedge basys_clock) begin
        if (reset) begin
            scan_count <= 0;
            active_digit <= 0;
        end else if (scan_count == 15'd24_999) begin
            scan_count <= 0;
            active_digit <= active_digit + 1'b1;
        end else scan_count <= scan_count + 1'b1;
    end

    reg [13:0] previous_coin_balance = 14'd100;
    reg coin_alert_meta = 0, coin_alert_sync = 0, previous_coin_alert = 0;
    reg [23:0] blink_count = 0;
    reg [2:0] blink_steps = 0;
    wire balance_visible = blink_steps == 0 || blink_steps[0];
    always @(posedge basys_clock) begin
        previous_coin_balance <= coin_balance;
        coin_alert_meta <= coin_alert_toggle;
        coin_alert_sync <= coin_alert_meta;
        previous_coin_alert <= coin_alert_sync;
        if (reset || !is_running) begin
            coin_alert_meta <= 0;
            coin_alert_sync <= 0;
            previous_coin_alert <= 0;
            blink_count <= 0;
            blink_steps <= 0;
        end
        else if (coin_balance != previous_coin_balance || coin_alert_sync != previous_coin_alert) begin
            blink_count <= 0;
            blink_steps <= 3'd4;
        end
        else if (blink_steps != 0) begin
            if (blink_count == BLINK_HALF_PERIOD - 1'b1) begin
                blink_count <= 0;
                blink_steps <= blink_steps - 1'b1;
            end
            else
                blink_count <= blink_count + 1'b1;
        end
    end

    always @(*) begin
        case (active_digit)
            2'd0: decimal_digit = coin_balance % 14'd10;
            2'd1: decimal_digit = (coin_balance / 14'd10) % 14'd10;
            2'd2: decimal_digit = (coin_balance / 14'd100) % 14'd10;
            2'd3: decimal_digit = (coin_balance / 14'd1000) % 14'd10;
            default: decimal_digit = 0;
        endcase
        SEG = 8'b11111111;
        AN = 4'b1111;
        if (is_running && balance_visible) begin
            case (active_digit)
                2'd0: AN = 4'b1110;
                2'd1: AN = 4'b1101;
                2'd2: AN = 4'b1011;
                2'd3: AN = 4'b0111;
                default: AN = 4'b1111;
            endcase
            case (decimal_digit)
                4'd0: SEG = 8'b11000000;
                4'd1: SEG = 8'b11111001;
                4'd2: SEG = 8'b10100100;
                4'd3: SEG = 8'b10110000;
                4'd4: SEG = 8'b10011001;
                4'd5: SEG = 8'b10010010;
                4'd6: SEG = 8'b10000010;
                4'd7: SEG = 8'b11111000;
                4'd8: SEG = 8'b10000000;
                4'd9: SEG = 8'b10010000;
                default: SEG = 8'b11111111;
            endcase
        end
    end

    // 96 x 64 pixels
    wire [6:0] x = my_pixel_index % 96;
    wire [6:0] y = my_pixel_index / 96;

    reg [6:0] top_bar_x_left = 0;
    reg [6:0] top_bar_x_right = 72;
    reg [6:0] top_bar_y_up = 0;
    reg [6:0] top_bar_y_down = 12;

    reg [6:0] side_bar_x_left = 84;
    reg [6:0] side_bar_x_right = 96;
    reg [6:0] side_bar_y_up = 14;
    reg [6:0] side_bar_y_down = 62;

    reg [6:0] extended_bar_x_left = 72;
    reg [6:0] extended_bar_x_right = 96;

    wire [6:0] menu_button_x_left = 3;
    wire [6:0] menu_button_x_right = 9;
    wire [6:0] menu_button_y_up = 2;
    wire [6:0] menu_button_y_down = 10;

    // Shop button
    wire [6:0] shop_button_x_left = 7'd16;
    wire [6:0] shop_button_x_right = shop_button_x_left + 7'd4;
    wire [6:0] shop_button_y_up = 7'd2;
    wire [6:0] shop_button_y_down = shop_button_y_up + 7'd8;

    // Next Wave button coordinates (declared BEFORE mouse_on_wave!)
    wire [6:0] wave_button_x_left = 24;
    wire [6:0] wave_button_x_right = top_bar_x_right;
    wire [6:0] wave_button_y_up = top_bar_y_up;
    wire [6:0] wave_button_y_down = top_bar_y_down;
    wire [6:0] wave_label_x_left = wave_button_x_left + 7'd7;
    wire [6:0] wave_label_y_up = wave_button_y_up + 7'd4;

    // Auto-hide panels when holding a block/turret/spike and hovering over their area
    wire placing_item = (selected_tetris != 0);
    wire hide_top_bar = placing_item && (mouse_y <= 12);
    wire hide_purchased_panel = placing_item && (mouse_x <= 36 && mouse_y >= 14 && mouse_y <= 48);
    wire hide_tetris_panel = placing_item && (mouse_x >= 72 && mouse_y >= 14);

    wire mouse_on_menu = !hide_top_bar && mouse_x > top_bar_x_left && mouse_x < top_bar_x_left + 7'd12 &&
                         mouse_y > top_bar_y_up && mouse_y < top_bar_y_down;
    wire mouse_on_shop = !hide_top_bar && mouse_x > 12 && mouse_x < 24 && mouse_y > 0 && mouse_y < 12;
    wire mouse_on_wave = !hide_top_bar && mouse_x > wave_button_x_left && mouse_x < wave_button_x_right &&
                         mouse_y > wave_button_y_up && mouse_y < wave_button_y_down;

    wire pixel_on_wave = !hide_top_bar && x >= wave_button_x_left && x <= wave_button_x_right &&
                         y >= wave_button_y_up && y <= wave_button_y_down;
    wire [6:0] label_offset_x = x - wave_label_x_left;
    wire [3:0] label_letter = label_offset_x / 7'd4;
    wire [1:0] label_column = label_offset_x % 7'd4;
    wire [2:0] label_row = y - wave_label_y_up;
    reg [14:0] label_bitmap;
    always @(*) begin
        case (label_letter)
            0: label_bitmap = 15'b101_111_111_111_101; // N
            1: label_bitmap = 15'b111_100_110_100_111; // E
            2: label_bitmap = 15'b101_101_010_101_101; // X
            3: label_bitmap = 15'b111_010_010_010_010; // T
            4: label_bitmap = 15'd0;
            5: label_bitmap = 15'b101_101_111_111_101; // W
            6: label_bitmap = 15'b010_101_111_101_101; // A
            7: label_bitmap = 15'b101_101_101_101_010; // V
            8: label_bitmap = 15'b111_100_110_100_111; // E
            default: label_bitmap = 15'd0;
        endcase
    end
    wire wave_label_pixel = !hide_top_bar && x >= wave_label_x_left && x <= wave_label_x_left + 7'd34 &&
                            y >= wave_label_y_up && y <= wave_label_y_up + 7'd4 &&
                            label_column < 3 && label_bitmap[14 - label_row * 3 - label_column];

    // Owned items panel (SW[1]): auto-hides when placing an item on the left side
    wire [6:0] purchased_panel_x_left = 0;
    wire [6:0] purchased_panel_x_right = 36;
    wire [6:0] purchased_panel_y_up = 14;
    wire [6:0] purchased_panel_y_down = 48;
    wire [6:0] purchased_header_y_down = 20;
    wire show_purchased = sw_items_panel && !hide_purchased_panel;
    wire pixel_on_purchased = show_purchased &&
                              x >= purchased_panel_x_left && x <= purchased_panel_x_right &&
                              y >= purchased_panel_y_up && y <= purchased_panel_y_down;
    wire [1:0] owned_row = (y - purchased_header_y_down - 7'd1) / 9;
    wire [1:0] owned_item = owned_row + 2'd1;
    wire [6:0] owned_row_y_up = purchased_header_y_down + 7'd1 + owned_row * 7'd9;
    wire [1:0] owned_count = owned_row < 3 ? item_counts[owned_row * 2 +: 2] : 2'd0;
    wire mouse_on_owned_row = show_purchased &&
                              mouse_x > purchased_panel_x_left && mouse_x < purchased_panel_x_right &&
                              mouse_y > purchased_header_y_down && mouse_y < purchased_panel_y_down &&
                              (mouse_y - purchased_header_y_down - 7'd1) % 9 < 8;
    wire [1:0] mouse_owned_row = (mouse_y - purchased_header_y_down - 7'd1) / 9;
    wire [3:0] mouse_owned_item = {2'b0, mouse_owned_row} + 4'd1;

    // Four pages: 1..3 powerups, 4..10 tetrominoes, 11 turret.
    // reg shop_open = 0;
    reg [1:0] shop_page = 0;
    wire [6:0] shop_panel_x_left = 38;
    wire [6:0] shop_panel_x_right = 70;
    wire [6:0] shop_panel_y_up = 14;
    wire [6:0] shop_panel_y_down = shop_page == 3 ? 7'd50 : 7'd62;
    wire [6:0] shop_header_y_down = 26;
    wire pixel_on_shop_panel = x >= shop_panel_x_left && x <= shop_panel_x_right &&
                               y >= shop_panel_y_up && y <= shop_panel_y_down;
    wire mouse_on_previous_page = mouse_x > 38 && mouse_x < 46 && mouse_y >= 20 && mouse_y < 26;
    wire mouse_on_next_page = mouse_x > 62 && mouse_x < 70 && mouse_y >= 20 && mouse_y < 26;
    wire mouse_on_shop_rows = mouse_x > shop_panel_x_left && mouse_x < shop_panel_x_right &&
                              mouse_y > shop_header_y_down && mouse_y < shop_panel_y_down &&
                              (mouse_y - shop_header_y_down) % 12 != 0;
    wire [1:0] mouse_shop_row = (mouse_y - shop_header_y_down) / 12;
    wire [3:0] mouse_shop_item = shop_page * 4'd3 + mouse_shop_row + 4'd1;
    wire [1:0] shop_row = (y - shop_header_y_down) / 12;
    wire [3:0] shop_row_item = shop_page * 4'd3 + shop_row + 4'd1;
    wire shop_row_valid = shop_row_item >= 1 && shop_row_item <= 11;
    wire shop_row_is_tetris = shop_row_item >= 4;
    wire [3:0] shop_row_tetris_item = shop_row_item - 4'd3;


    always @(*) begin
        hovered_powerup = 0;
        if (is_running && game_state == 1  && !menu_confirmation_active) begin
            if (mouse_on_owned_row && mouse_owned_row < 3)
                hovered_powerup = mouse_owned_row + 1'b1;
            else if (shop_open && mouse_on_shop_rows && mouse_shop_item >= 1 && mouse_shop_item <= 3)
                hovered_powerup = mouse_shop_item[1:0];
        end
    end

    wire [1:0] shop_row_count = !shop_row_valid ? 2'd0 :
                                shop_row_is_tetris ? tetris_counts[(shop_row_tetris_item - 1'b1) * 2 +: 2] :
                                item_counts[(shop_row_item - 1'b1) * 2 +: 2];

    // Right tetris/turret panel (SW[2]): auto-hides when placing an item on the right side
    wire show_tetris_panel = sw_items_panel && !hide_tetris_panel;
    wire mouse_on_tetris = show_tetris_panel && mouse_x > extended_bar_x_left && mouse_x < extended_bar_x_right &&
                           mouse_y > side_bar_y_up && mouse_y < side_bar_y_down &&
                           (mouse_x - extended_bar_x_left) % 12 != 0 && (mouse_y - side_bar_y_up) % 12 != 0;
    wire [1:0] mouse_tetris_row = (mouse_y - side_bar_y_up) / 12;
    wire [3:0] mouse_tetris_item = mouse_x > side_bar_x_left ? mouse_tetris_row + 4'd1 : mouse_tetris_row + 4'd5;
    wire pixel_on_tetris = show_tetris_panel && x >= extended_bar_x_left && x <= extended_bar_x_right &&
                           y >= side_bar_y_up && y <= side_bar_y_down;
    wire [1:0] tetris_row = (y - side_bar_y_up) / 12;
    wire [3:0] tetris_item = x >= side_bar_x_left ? tetris_row + 4'd1 : tetris_row + 4'd5;
    wire tetris_item_valid = tetris_item >= 1 && tetris_item <= 8;
    wire [1:0] tetris_count = tetris_item_valid ? tetris_counts[(tetris_item - 1'b1) * 2 +: 2] : 2'd0;
    wire tetris_available = tetris_item_valid && tetris_count != 0;
    wire [6:0] tetris_count_x_left = tetris_item == 8 ? extended_bar_x_left + 7'd9 :
                                  (x >= side_bar_x_left ? side_bar_x_left : extended_bar_x_left) + 7'd5;
    wire [6:0] tetris_count_y_up = side_bar_y_up + tetris_row * 7'd12 + (tetris_item == 8 ? 7'd4 : 7'd7);
    wire [6:0] tetris_count_column = x - tetris_count_x_left;
    wire [6:0] tetris_count_row = y - tetris_count_y_up;

    assign hovered_tetris = !is_running || game_state != 1 || menu_confirmation_active ? 4'd0 :
                            mouse_on_tetris ? mouse_tetris_item :
                            shop_open && mouse_on_shop_rows && mouse_shop_item >= 4 && mouse_shop_item <= 11 ? mouse_shop_item - 4'd3 : 4'd0;
                            
    reg purchase_ack_meta = 0, purchase_ack_sync = 0;
    always @(posedge basys_clock) begin
        purchase_ack_meta <= purchase_ack;
        purchase_ack_sync <= purchase_ack_meta;
        if (reset || !is_running) begin
            shop_open <= 0;
            shop_page <= 0;
            purchase_request <= 0;
            purchase_item <= 0;
            select_owned <= 0;
            purchase_is_tetris <= 0;
            purchase_ack_meta <= 0;
            purchase_ack_sync <= 0;
        end
        else if (game_state == 0 || tutorial_close_shop)
            shop_open <= 0;
        else if (!return_to_wave && !menu_confirmation_active) begin
            if (shop_open && menu_left_press && !menu_right_press) begin
                if (shop_page == 0)
                    shop_page <= 3;
                else
                    shop_page <= shop_page - 1'b1;
            end
            else if (shop_open && menu_right_press && !menu_left_press) begin
                if (shop_page == 3)
                    shop_page <= 0;
                else
                    shop_page <= shop_page + 1'b1;
            end
            else if (mouse_click) begin
                if (mouse_on_shop) begin
                    shop_open <= !shop_open;
                    shop_page <= 0;
                end
                else if (shop_open && mouse_on_previous_page) begin
                    if (shop_page == 0)
                        shop_page <= 3;
                    else
                        shop_page <= shop_page - 1'b1;
                end
                else if (shop_open && mouse_on_next_page) begin
                    if (shop_page == 3)
                        shop_page <= 0;
                    else
                        shop_page <= shop_page + 1'b1;
                end
                else if (purchase_request == purchase_ack_sync) begin
                    if (mouse_on_owned_row && mouse_owned_item == 3 && item_counts[mouse_owned_row * 2 +: 2] != 0) begin
                        purchase_item <= mouse_owned_item;
                        select_owned <= 1;
                        purchase_is_tetris <= 0;
                        purchase_request <= !purchase_request;
                        shop_open <= 0;
                    end
                    else if (shop_open && mouse_on_shop_rows && mouse_shop_item >= 1 && mouse_shop_item <= 11) begin
                        purchase_item <= mouse_shop_item >= 4 ? mouse_shop_item - 4'd3 : mouse_shop_item;
                        select_owned <= 0;
                        purchase_is_tetris <= mouse_shop_item >= 4;
                        purchase_request <= !purchase_request;
                    end
                    else if (mouse_on_tetris && tetris_counts[(mouse_tetris_item - 1'b1) * 2 +: 2] != 0) begin
                        purchase_item <= mouse_tetris_item;
                        select_owned <= 1;
                        purchase_is_tetris <= 1;
                        purchase_request <= !purchase_request;
                        shop_open <= 0;
                    end
                end
            end
        end
    end

    wire [6:0] shop_row_y_up = shop_header_y_down + shop_row * 7'd12;
    reg [13:0] shop_row_price;
    always @(*) begin
        shop_row_price = 0;
        if (shop_row_valid) begin
            if (shop_row_is_tetris)
                shop_row_price = tetris_prices[(shop_row_tetris_item - 1'b1) * 14 +: 14];
            else
                shop_row_price = shop_prices[(shop_row_item - 1'b1) * 14 +: 14];
        end
    end
    wire shop_row_available = shop_row_valid && shop_row_count < 2'd3 && coin_balance >= shop_row_price;

    wire [3:0] name_item = pixel_on_purchased ? {2'b0, owned_item} : shop_row_item;
    reg [47:0] item_name;
    always @(*) begin
        case (name_item)
            1: item_name = "FREEZE";
            2: item_name = "BOMB  ";
            3: item_name = "BOOST ";
            4: item_name = "I BLK ";
            5: item_name = "J BLK ";
            6: item_name = "L BLK ";
            7: item_name = "O BLK ";
            8: item_name = "S BLK ";
            9: item_name = "T BLK ";
            10: item_name = "Z BLK ";
            11: item_name = "TURRET";
            default: item_name = "      ";
        endcase
    end

    reg [6:0] shop_text_x_left, shop_text_y_up;
    reg [1:0] shop_text_kind;
    always @(*) begin
        shop_text_x_left = 47;
        shop_text_y_up = shop_row_y_up + 7'd1;
        shop_text_kind = 0;
        if (y < 20) begin
            shop_text_x_left = 47;
            shop_text_y_up = 15;
            shop_text_kind = 1;
        end
        else if (y < shop_header_y_down) begin
            shop_text_x_left = 40;
            shop_text_y_up = 21;
            shop_text_kind = 3;
        end
        else if (y >= shop_row_y_up + 7'd7) begin
            shop_text_y_up = shop_row_y_up + 7'd7;
            shop_text_kind = 2;
        end
    end
    wire [6:0] shop_text_offset_x = x - shop_text_x_left;
    wire [4:0] shop_text_letter = shop_text_offset_x / 4;
    wire [1:0] shop_text_column = shop_text_offset_x % 4;
    wire [6:0] shop_text_row = y - shop_text_y_up;
    reg [7:0] shop_character;
    always @(*) begin
        shop_character = " ";
        case (shop_text_kind)
            1: begin
                case (shop_text_letter)
                    0: shop_character = "S";
                    1: shop_character = "H";
                    2: shop_character = "O";
                    3: shop_character = "P";
                    default: shop_character = " ";
                endcase
            end
            2: begin
                if (shop_row_valid) begin
                    case (shop_text_letter)
                        0: shop_character = "$";
                        1: shop_character = shop_row_price >= 1000 ? "0" + (shop_row_price / 1000) % 10 : " ";
                        2: shop_character = shop_row_price >= 100 ? "0" + (shop_row_price / 100) % 10 : " ";
                        3: shop_character = shop_row_price >= 10 ? "0" + (shop_row_price / 10) % 10 : " ";
                        4: shop_character = "0" + shop_row_price % 10;
                        default: shop_character = " ";
                    endcase
                end
            end
            3: begin
                case (shop_text_letter)
                    0: shop_character = "<";
                    2: shop_character = "1" + shop_page;
                    3: shop_character = "/";
                    4: shop_character = "4";
                    6: shop_character = ">";
                    default: shop_character = " ";
                endcase
            end
            default: begin
                if (shop_text_letter < 6)
                    shop_character = item_name[47 - shop_text_letter * 8 -: 8];
            end
        endcase
    end

    wire [6:0] owned_text_y_up = y < purchased_header_y_down ? 7'd15 : owned_row_y_up + 7'd2;
    wire [6:0] owned_text_x_left = y < purchased_header_y_down ? 7'd9 : (x < 26 ? 7'd2 : 7'd32);
    wire [6:0] owned_text_offset_x = x - owned_text_x_left;
    wire [4:0] owned_text_letter = owned_text_offset_x / 4;
    wire [1:0] owned_text_column = owned_text_offset_x % 4;
    wire [6:0] owned_text_row = y - owned_text_y_up;
    reg [7:0] owned_character;
    always @(*) begin
        owned_character = " ";
        if (y < purchased_header_y_down) begin
            case (owned_text_letter)
                0: owned_character = "O";
                1: owned_character = "W";
                2: owned_character = "N";
                3: owned_character = "E";
                4: owned_character = "D";
                default: owned_character = " ";
            endcase
        end
        else if (owned_row < 3) begin
            if (x < 26) begin
                if (owned_text_letter < 6)
                    owned_character = item_name[47 - owned_text_letter * 8 -: 8];
            end
            else begin
                case (owned_text_letter)
                    0: owned_character = "0" + owned_count;
                    default: owned_character = " ";
                endcase
            end
        end
    end
    wire [7:0] text_character = pixel_on_tetris ? "0" + tetris_count : pixel_on_purchased ? owned_character : shop_character;
    wire [6:0] text_row = pixel_on_tetris ? tetris_count_row : pixel_on_purchased ? owned_text_row : shop_text_row;
    wire [1:0] text_column = pixel_on_tetris ? tetris_count_column[1:0] : pixel_on_purchased ? owned_text_column : shop_text_column;
    reg [14:0] text_bitmap;
    always @(*) begin
        case (text_character)
            "A": text_bitmap = 15'b010_101_111_101_101;
            "B": text_bitmap = 15'b110_101_110_101_110;
            "D": text_bitmap = 15'b110_101_101_101_110;
            "E": text_bitmap = 15'b111_100_110_100_111;
            "F": text_bitmap = 15'b111_100_110_100_100;
            "H": text_bitmap = 15'b101_101_111_101_101;
            "I": text_bitmap = 15'b111_010_010_010_111;
            "J": text_bitmap = 15'b001_001_001_101_111;
            "K": text_bitmap = 15'b101_101_110_101_101;
            "L": text_bitmap = 15'b100_100_100_100_111;
            "M": text_bitmap = 15'b101_111_111_101_101;
            "N": text_bitmap = 15'b101_111_111_111_101;
            "O": text_bitmap = 15'b111_101_101_101_111;
            "P": text_bitmap = 15'b111_101_111_100_100;
            "R": text_bitmap = 15'b110_101_110_101_101;
            "S": text_bitmap = 15'b111_100_111_001_111;
            "T": text_bitmap = 15'b111_010_010_010_010;
            "U": text_bitmap = 15'b101_101_101_101_111;
            "W": text_bitmap = 15'b101_101_111_111_101;
            "X": text_bitmap = 15'b101_101_010_101_101;
            "Z": text_bitmap = 15'b111_001_010_100_111;
            "$": text_bitmap = 15'b011_110_111_011_110;
            "0": text_bitmap = 15'b111_101_101_101_111;
            "1": text_bitmap = 15'b010_110_010_010_111;
            "2": text_bitmap = 15'b111_001_111_100_111;
            "3": text_bitmap = 15'b111_001_111_001_111;
            "4": text_bitmap = 15'b101_101_111_001_001;
            "5": text_bitmap = 15'b111_100_111_001_111;
            "6": text_bitmap = 15'b111_100_111_101_111;
            "7": text_bitmap = 15'b111_001_010_010_010;
            "8": text_bitmap = 15'b111_101_111_101_111;
            "9": text_bitmap = 15'b111_101_111_001_111;
            "<": text_bitmap = 15'b001_010_100_010_001;
            ">": text_bitmap = 15'b100_010_001_010_100;
            "/": text_bitmap = 15'b001_001_010_100_100;
            default: text_bitmap = 0;
        endcase
    end
    wire text_pixel = text_row < 5 && text_column < 3 && text_bitmap[14 - text_row * 3 - text_column];
    wire tetris_count_pixel = tetris_count_column < 3 && tetris_count_row < 5 && text_pixel;
    wire purchased_text_pixel = x >= owned_text_x_left && x < purchased_panel_x_right && text_pixel;
    wire shop_text_pixel = x >= shop_text_x_left && x < shop_panel_x_right && text_pixel;

    wire [3:0] icon_item = pixel_on_purchased ? {2'b0, owned_item} : shop_row_item;
    wire [6:0] icon_x_left = pixel_on_purchased ? 7'd26 : shop_panel_x_left + 7'd1;
    wire [6:0] icon_y_up = pixel_on_purchased ? owned_row_y_up + 7'd1 : shop_row_y_up + 7'd3;

    reg [34:0] item_icon_bitmap;
    reg [15:0] item_icon_colour;
    always @(*) begin
        item_icon_bitmap = 0;
        item_icon_colour = 16'b11111_111111_11111;
        case (icon_item)
            1: begin
                item_icon_bitmap = 35'b00100_10101_01110_11111_01110_10101_00100;
                item_icon_colour = 16'b01010_111111_11111;
            end
            2: begin
                item_icon_bitmap = 35'b00010_00100_01110_11111_11111_11111_01110;
                item_icon_colour = 16'b11111_001000_00100;
            end
            3: begin
                item_icon_bitmap = 35'b01110_10001_10101_10101_10101_10001_01110;
                item_icon_colour = 16'b11111_110100_01101;
                if (coin_boost_active) begin
                    case (boost_glow)
                        0: item_icon_colour = 16'b10100_011100_00000;
                        1: item_icon_colour = 16'b11100_100100_00000;
                        2: item_icon_colour = 16'b11111_110100_00100;
                        3: item_icon_colour = 16'b11111_111111_10000;
                    endcase
                end
            end
            default: begin
                item_icon_bitmap = 0;
                item_icon_colour = 16'b11111_111111_11111;
            end
        endcase
    end
    wire [6:0] icon_column = x - icon_x_left;
    wire [6:0] icon_row = y - icon_y_up;
    wire item_icon_pixel = icon_column < 5 && icon_row < 7 &&
                           item_icon_bitmap[34 - icon_row * 5 - icon_column];
    // Shop numbering 4-10 -> builder numbering 1-7
    wire [3:0] selected_block = shop_row_item - 4'd3;
    wire [2:0] shop_tetris_shape = shop_row_item - 4'd4;
    wire shop_block_pixel, shop_turret_pixel;
    wire [15:0] shop_block_colour, shop_turret_colour;
    small_block_renderer unit_shop_block_renderer (.origin_x(icon_x_left), .origin_y(icon_y_up[5:0]),
                                                   .X(x), .Y(y[5:0]), .tetris_colour(shop_tetris_shape),
                                                   .tetris_block(shop_tetris_shape),
                                                   .block_pixel(shop_block_pixel), .block_colour(shop_block_colour));
                                                   
    turret_renderer unit_shop_turret_renderer (.origin_x(icon_x_left), .origin_y(icon_y_up[5:0]),
                                              .X(x), .Y(y[5:0]),
                                              .turret_pixel(shop_turret_pixel), .turret_colour(shop_turret_colour));

    always @(posedge basys_clock) begin
        if (reset || !is_running || game_state == 0)
            return_to_wave <= 0;
        else if (mouse_click && mouse_on_wave && !menu_confirmation_active)
            return_to_wave <= 1;
    end

    // The menu click opens a confirmation before a restart can be requested.
    assign menu_request = !reset && is_running && game_state && !return_to_wave &&
                          !menu_confirmation_active && mouse_click && mouse_on_menu;


    wire [6:0] menu_left = extended_bar_x_left;
    wire [6:0] menu_right = extended_bar_x_right;

    wire tetris_0, tetris_1, tetris_2, tetris_3, tetris_4, tetris_5, tetris_6;
    wire [15:0] tetris_0_colour, tetris_1_colour, tetris_2_colour, tetris_3_colour;
    wire [15:0] tetris_4_colour, tetris_5_colour, tetris_6_colour;

    wire [6:0] turret_x_left = extended_bar_x_left + 7'd1;
    wire [5:0] turret_y_up = side_bar_y_up + 7'd38;
    wire turret_pixel;
    wire [15:0] turret_colour;
    turret_renderer unit_turret_renderer (.origin_x(turret_x_left), .origin_y(turret_y_up),
                                         .X(x), .Y(y[5:0]),
                                         .turret_pixel(turret_pixel), .turret_colour(turret_colour));

    small_block_renderer unit_small_block_renderer_0 (.origin_x(7'd87), .origin_y(6'd17), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd0), .tetris_block(3'd0),
                                                    .block_pixel(tetris_0), .block_colour(tetris_0_colour));
    small_block_renderer unit_small_block_renderer_1 (.origin_x(7'd88), .origin_y(6'd28), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd1), .tetris_block(3'd1),
                                                    .block_pixel(tetris_1), .block_colour(tetris_1_colour));
    small_block_renderer unit_small_block_renderer_2 (.origin_x(7'd88), .origin_y(6'd40), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd2), .tetris_block(3'd2),
                                                    .block_pixel(tetris_2), .block_colour(tetris_2_colour));
    small_block_renderer unit_small_block_renderer_3 (.origin_x(7'd89), .origin_y(6'd52), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd3), .tetris_block(3'd3),
                                                    .block_pixel(tetris_3), .block_colour(tetris_3_colour));
    small_block_renderer unit_small_block_renderer_4 (.origin_x(7'd76), .origin_y(6'd16), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd4), .tetris_block(3'd4),
                                                    .block_pixel(tetris_4), .block_colour(tetris_4_colour));
    small_block_renderer unit_small_block_renderer_5 (.origin_x(7'd76), .origin_y(6'd28), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd5), .tetris_block(3'd5),
                                                    .block_pixel(tetris_5), .block_colour(tetris_5_colour));
    small_block_renderer unit_small_block_renderer_6 (.origin_x(7'd76), .origin_y(6'd40), .X(x), .Y(y[5:0]),
                                                    .tetris_colour(3'd6), .tetris_block(3'd6),
                                                    .block_pixel(tetris_6), .block_colour(tetris_6_colour));

    assign shop_pixel = is_running && game_state &&
        ((!hide_top_bar && x <= 72 && y <= 12) ||
         (shop_open && pixel_on_shop_panel) ||
         pixel_on_tetris ||
         pixel_on_purchased);

    assign mouse_over_ui = is_running && game_state &&
        ((!hide_top_bar && mouse_x <= 72 && mouse_y <= 12) ||
         (shop_open && mouse_x >= 38 && mouse_x <= 70 && mouse_y >= 14 && mouse_y <= 62) ||
         (show_tetris_panel && mouse_x >= 72 && mouse_x <= 95 && mouse_y >= 14 && mouse_y <= 62) ||
         (show_purchased && mouse_x <= 36 && mouse_y >= 14 && mouse_y <= 48));

    always @(*) begin
        oled_colour = 16'b10100_101000_10100;
        if (is_running && game_state == 1) begin
            if (!hide_top_bar && x >= menu_button_x_left && x <= menu_button_x_right &&
                (y == menu_button_y_up || y == menu_button_y_up + 7'd4 ||
                 y == menu_button_y_down)) begin
                oled_colour = 16'b11111_111111_11111;
            end
            else if (!hide_top_bar &&
                     ((x == shop_button_x_left + 7'd2 &&
                       y >= shop_button_y_up && y <= shop_button_y_down) ||
                      (y == shop_button_y_up + 7'd1 &&
                       x >= shop_button_x_left + 7'd1 && x <= shop_button_x_right) ||
                      (x == shop_button_x_left &&
                       y >= shop_button_y_up + 7'd2 && y <= shop_button_y_up + 7'd3) ||
                      (y == shop_button_y_up + 7'd4 &&
                       x >= shop_button_x_left + 7'd1 && x <= shop_button_x_right - 7'd1) ||
                      (x == shop_button_x_right &&
                       y >= shop_button_y_down - 7'd3 && y <= shop_button_y_down - 7'd2) ||
                      (y == shop_button_y_down - 7'd1 &&
                       x >= shop_button_x_left && x <= shop_button_x_right - 7'd1))) begin
                oled_colour = 16'b11111_111111_11111;
            end
            else if (wave_label_pixel) begin
                oled_colour = 16'b11111_111111_11111;
            end
            else if (pixel_on_wave) begin
                if (x == wave_button_x_left || x == wave_button_x_right ||
                    y == wave_button_y_up || y == wave_button_y_down)
                    oled_colour = 16'b00000_000000_00000;
                else if (mouse_left && mouse_on_wave)
                    oled_colour = 16'b10000_100000_10000;
                else
                    oled_colour = 16'b01000_010000_01000;
            end
            else if (!hide_top_bar && x >= top_bar_x_left && x <= top_bar_x_right &&
                     y >= top_bar_y_up && y <= top_bar_y_down) begin
                if (x == top_bar_x_left || x == top_bar_x_right ||
                    y == top_bar_y_up   || y == top_bar_y_down ||
                   (x - top_bar_x_left) % 12 == 0) begin
                    oled_colour = 16'b00000_000000_00000;
                end
                else if (mouse_left && mouse_x > top_bar_x_left && mouse_x < top_bar_x_right &&
                         mouse_y > top_bar_y_up && mouse_y < top_bar_y_down &&
                         (mouse_x - top_bar_x_left) % 12 != 0 &&
                         (x - top_bar_x_left) / 12 == (mouse_x - top_bar_x_left) / 12) begin
                    oled_colour = 16'b10000_100000_10000;
                end
                else if (shop_open && x > 12 && x < 24)
                    oled_colour = 16'b00000_100101_10000;
                else begin
                    oled_colour = 16'b01000_010000_01000;
                end
            end
            else if (pixel_on_purchased) begin
                if (x == purchased_panel_x_left || x == purchased_panel_x_right ||
                    y == purchased_panel_y_up || y == purchased_panel_y_down || y == purchased_header_y_down)
                    oled_colour = 16'b00000_000000_00000;
                else if (y > purchased_header_y_down && item_icon_pixel)
                    oled_colour = owned_count != 0 || (owned_item == 3 && coin_boost_active) ?
                                  item_icon_colour : 16'b10111_101110_10111;
                else if (purchased_text_pixel)
                    oled_colour = 16'b11111_111111_11111;
                else if (y < purchased_header_y_down)
                    oled_colour = 16'b01100_011000_01100;
                else if (mouse_on_owned_row && mouse_owned_row == owned_row && owned_count != 0)
                    oled_colour = mouse_left ? 16'b10000_100000_10000 : 16'b01100_011000_01100;
                else
                    oled_colour = 16'b01000_010000_01000;
            end
            else if (shop_open && pixel_on_shop_panel) begin
                if (x == shop_panel_x_left || x == shop_panel_x_right ||
                    y == shop_panel_y_up || y == shop_panel_y_down ||
                    (y >= shop_header_y_down && (y - shop_header_y_down) % 12 == 0))
                    oled_colour = 16'b00000_000000_00000;
                else if (shop_text_pixel)
                    oled_colour = 16'b11111_111111_11111;
                else if (item_icon_pixel)
                    oled_colour = shop_row_available ? item_icon_colour : 16'b10111_101110_10111;
                else if (shop_row_item >= 4 && shop_row_item <= 10 && shop_block_pixel)
                    oled_colour = shop_row_available ? shop_block_colour : 16'b10111_101110_10111;
                else if (shop_row_item == 11 && shop_turret_pixel)
                    oled_colour = shop_row_available ? shop_turret_colour : 16'b10111_101110_10111;
                else if (y < shop_header_y_down)
                    oled_colour = 16'b00000_100101_10000;
                else if (shop_row_available && mouse_on_shop_rows && mouse_shop_row == shop_row)
                    oled_colour = mouse_left ? 16'b01101_011011_01101 : 16'b01000_010000_01000;
                else
                    oled_colour = 16'b00100_001000_00100;
            end
            else if (pixel_on_tetris) begin
                if (x == menu_left || x == menu_right || (x - menu_left) % 12 == 0 ||
                    y == side_bar_y_up || y == side_bar_y_down ||
                   (y - side_bar_y_up) % 12 == 0) begin
                    oled_colour = 16'b00000_000000_00000;
                end
                else if (tetris_count_pixel)
                    oled_colour = 16'b11111_111111_11111;
                else if (turret_pixel)
                    oled_colour = tetris_available ? turret_colour : 16'b10111_101110_10111;
                else if (tetris_0)
                    oled_colour = tetris_available ? tetris_0_colour : 16'b10111_101110_10111;
                else if (tetris_1)
                    oled_colour = tetris_available ? tetris_1_colour : 16'b10111_101110_10111;
                else if (tetris_2)
                    oled_colour = tetris_available ? tetris_2_colour : 16'b10111_101110_10111;
                else if (tetris_3)
                    oled_colour = tetris_available ? tetris_3_colour : 16'b10111_101110_10111;
                else if (tetris_4)
                    oled_colour = tetris_available ? tetris_4_colour : 16'b10111_101110_10111;
                else if (tetris_5)
                    oled_colour = tetris_available ? tetris_5_colour : 16'b10111_101110_10111;
                else if (tetris_6)
                    oled_colour = tetris_available ? tetris_6_colour : 16'b10111_101110_10111;
                else if (selected_tetris == tetris_item)
                    oled_colour = 16'b00000_100101_10000;
                else if (mouse_left && mouse_x > menu_left && mouse_x < menu_right &&
                         mouse_y > side_bar_y_up && mouse_y < side_bar_y_down &&
                         (mouse_x - menu_left) % 12 != 0 &&
                         (mouse_y - side_bar_y_up) % 12 != 0 &&
                         (x - menu_left) / 12 == (mouse_x - menu_left) / 12 &&
                         (y - side_bar_y_up) / 12 == (mouse_y - side_bar_y_up) / 12) begin
                    oled_colour = 16'b10000_100000_10000;
                end
                else begin
                    oled_colour = 16'b01000_010000_01000;
                end
            end
        end
    end
endmodule