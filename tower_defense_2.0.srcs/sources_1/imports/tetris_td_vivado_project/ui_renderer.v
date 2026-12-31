`timescale 1ns / 1ps

module ui_renderer(
    input basys_clock, reset, is_running, game_state,
    input [1:0] difficulty,
    input [12:0] my_pixel_index,
    input [6:0] mouse_x, input [5:0] mouse_y,
    input mouse_left, mouse_click,
    input menu_left_press,
    input menu_right_press,
    input SW,
    input [13:0] coin_balance,
    input [41:0] shop_prices,
    input [5:0] item_counts,
    input coin_boost_active, input [1:0] boost_glow,
    input [15:0] tetris_counts,
    input [111:0] tetris_prices,
    input [3:0] selected_tetris,
    input purchase_ack, coin_alert_toggle,
    input [6:0] level_number,
    input [5:0] mode_seconds_left,
    input [3:0] base_health,
    output purchase_request,
    output [3:0] purchase_item,
    output select_owned,
    output purchase_is_tetris,
    output wave_powerup_click,
    output [1:0] wave_powerup_item,
    output return_to_wave, restart_game, menu_confirmation_active,
    output [15:0] oled_colour,
    output ui_pixel, mouse_over_ui,
    output [7:0] SEG, output [3:0] AN
);
    wire [15:0] shop_colour, hud_colour;
    wire shop_pixel, hud_pixel, shop_mouse, shop_is_open;
    wire [1:0] shop_hovered_powerup, wave_hovered_powerup;
    wire [3:0] hovered_tetris;
    wire menu_request, confirmation_open, confirmation_pixel;
    wire [15:0] confirmation_colour;

    wire tutorial_active, tutorial_pixel, tutorial_close_shop;
    wire [15:0] tutorial_colour;

    // Pauses the 60s build countdown when either the Pause Menu OR Easy Tutorial is open
    wire pause_modal_open = confirmation_open || menu_request;
    assign menu_confirmation_active = pause_modal_open || tutorial_active;

    wire [1:0] hovered_powerup = game_state ? shop_hovered_powerup : wave_hovered_powerup;
    wire tooltip_is_tetris = game_state == 1 && hovered_tetris != 0;
    wire [3:0] tooltip_item = (pause_modal_open || tutorial_active || selected_tetris != 0) ? 4'd0 :
                                tooltip_is_tetris ? hovered_tetris :
                                {2'b0, hovered_powerup};
    wire [13:0] tooltip_price = tooltip_item == 0 ? 14'd0 :
                               tooltip_is_tetris ? tetris_prices[(tooltip_item - 1'b1) * 14 +: 14] :
                               shop_prices[(tooltip_item - 1'b1) * 14 +: 14];
    wire [1:0] tooltip_owned = tooltip_item == 0 ? 2'd0 :
                              tooltip_is_tetris ? tetris_counts[(tooltip_item - 1'b1) * 2 +: 2] :
                              item_counts[(tooltip_item - 1'b1) * 2 +: 2];
    wire tooltip_pixel;
    wire [15:0] tooltip_colour;

    assign wave_powerup_click = is_running && !game_state && mouse_click && (wave_hovered_powerup != 0);
    assign wave_powerup_item  = wave_hovered_powerup;

    // Note: shop_display receives confirmation_open (not tutorial_active) on menu_confirmation_active
    // so the player can still click $ and buy items during Tutorial Steps 1..3!
    shop_display shop(
        .basys_clock(basys_clock), .reset(reset), .is_running(is_running), .game_state(game_state),
        .sw_items_panel(SW && !tutorial_active),
        .mouse_x(mouse_x), .mouse_y({1'b0, mouse_y}), .mouse_left(mouse_left), .mouse_click(mouse_click), 
        .menu_left_press(menu_left_press), .menu_right_press(menu_right_press), 
        .coin_balance(coin_balance), .shop_prices(shop_prices), .coin_alert_toggle(coin_alert_toggle),
        .tetris_prices(tetris_prices), .tetris_counts(tetris_counts), .purchase_ack(purchase_ack),
        .item_counts(item_counts), .selected_tetris(selected_tetris),
        .coin_boost_active(coin_boost_active), .boost_glow(boost_glow),
        .purchase_request(purchase_request), .purchase_item(purchase_item), .select_owned(select_owned),
        .purchase_is_tetris(purchase_is_tetris), .my_pixel_index(my_pixel_index), .oled_colour(shop_colour),
        .SEG(SEG), .AN(AN), .return_to_wave(return_to_wave), 
        .menu_confirmation_active(confirmation_open),
        .tutorial_close_shop(tutorial_close_shop),
        .shop_is_open(shop_is_open),
        .menu_request(menu_request),
        .hovered_powerup(shop_hovered_powerup), .hovered_tetris(hovered_tetris),
        .shop_pixel(shop_pixel), .mouse_over_ui(shop_mouse)
    );

    menu_confirmation confirmation(
        .basys_clock(basys_clock), .reset(reset), .is_running(is_running), .game_state(game_state),
        .open_request(menu_request), .mouse_x(mouse_x), .mouse_y(mouse_y),
        .mouse_left(mouse_left), .mouse_click(mouse_click), .my_pixel_index(my_pixel_index),
        .active(confirmation_open), .restart_game(restart_game),
        .dialog_pixel(confirmation_pixel), .oled_colour(confirmation_colour)
    );

    tutorial_overlay tutorial(
        .basys_clock(basys_clock), .reset(reset), .is_running(is_running), .game_state(game_state),
        .difficulty(difficulty), .shop_is_open(shop_is_open), .tetris_counts(tetris_counts),
        .mouse_x(mouse_x), .mouse_y(mouse_y), .mouse_left(mouse_left), .mouse_click(mouse_click && !confirmation_open),
        .my_pixel_index(my_pixel_index),
        .tutorial_active(tutorial_active), .close_shop_pulse(tutorial_close_shop),
        .tutorial_pixel(tutorial_pixel), .oled_colour(tutorial_colour)
    );

    wave_display hud(
        .basys_clock(basys_clock), .reset(reset),
        .is_running(is_running), .game_state(game_state), .show_items(SW),
        .item_counts(item_counts), .coin_boost_active(coin_boost_active), .boost_glow(boost_glow),
        .selected_tetris(selected_tetris),
        .level_number(level_number), .mode_seconds_left(mode_seconds_left), .base_health(base_health),
        .mouse_x(mouse_x), .mouse_y({1'b0, mouse_y}),
        .my_pixel_index(my_pixel_index), .oled_colour(hud_colour),
        .hovered_powerup(wave_hovered_powerup), .ui_pixel(hud_pixel)
    );

    item_tooltip tooltip(
        .is_running(is_running), .item_id(tooltip_item), .is_tetris(tooltip_is_tetris),
        .item_price(tooltip_price), .owned_count(tooltip_owned), .my_pixel_index(my_pixel_index),
        .tooltip_pixel(tooltip_pixel), .tooltip_colour(tooltip_colour)
    );

    wire placing_item = (selected_tetris != 0);
    wire hide_top_hud = placing_item && (mouse_y <= 12);
    wire show_wave_items = !game_state && (mouse_x <= 12);

    assign ui_pixel = confirmation_pixel || tutorial_pixel || tooltip_pixel || shop_pixel || hud_pixel;
    assign oled_colour = confirmation_pixel ? confirmation_colour :
                         tutorial_pixel ? tutorial_colour :
                         tooltip_pixel ? tooltip_colour :
                         shop_pixel ? shop_colour : hud_colour;
    assign mouse_over_ui = menu_confirmation_active || shop_mouse || (is_running &&
        ((mouse_x < 8 || (show_wave_items && mouse_y <= 27)) ||
         (!hide_top_hud && mouse_x >= 72 && mouse_x <= 94 && mouse_y <= 8)));
endmodule

// Interactive Easy-Mode Onboarding Tutorial
module tutorial_overlay(
    input basys_clock, reset, is_running, game_state,
    input [1:0] difficulty,
    input shop_is_open,
    input [15:0] tetris_counts,
    input [6:0] mouse_x, input [5:0] mouse_y,
    input mouse_left, mouse_click,
    input [12:0] my_pixel_index,
    output tutorial_active,
    output reg close_shop_pulse = 0,
    output reg tutorial_pixel,
    output reg [15:0] oled_colour
);
    localparam [2:0] TUT_DONE  = 3'd0,
                     TUT_STEP1 = 3'd1,
                     TUT_STEP2 = 3'd2,
                     TUT_STEP3 = 3'd3,
                     TUT_STEP4 = 3'd4;

    reg [2:0] step = TUT_DONE;
    reg prev_running = 0;
    assign tutorial_active = is_running && game_state && (step != TUT_DONE);

    wire has_turret = (tetris_counts[15:14] != 2'd0);
    wire has_block  = (tetris_counts[13:0]  != 14'd0);

    wire [6:0] x = my_pixel_index % 96;
    wire [5:0] y = my_pixel_index / 96;

    wire pixel_on_ok = (step == TUT_STEP4) &&
                       x >= 7'd58 && x <= 7'd88 && y >= 6'd48 && y <= 6'd57;
    wire mouse_on_ok = (step == TUT_STEP4) &&
                       mouse_x >= 7'd58 && mouse_x <= 7'd88 &&
                       mouse_y >= 6'd48 && mouse_y <= 6'd57;

    always @(posedge basys_clock) begin
        close_shop_pulse <= 1'b0;
        prev_running     <= is_running;
        if (reset || !is_running) begin
            step <= TUT_DONE;
        end
        else if (!prev_running && is_running) begin
            if (difficulty == 2'd1)
                step <= TUT_STEP1;
            else
                step <= TUT_DONE;
        end
        else if (!game_state) begin
            step <= TUT_DONE;
        end
        else begin
            case (step)
                TUT_STEP1: begin
                    if (shop_is_open)
                        step <= TUT_STEP2;
                end
                TUT_STEP2: begin
                    if (has_turret && has_block) begin
                        step             <= TUT_STEP4;
                        close_shop_pulse <= 1'b1;
                    end
                    else if (has_turret)
                        step <= TUT_STEP3;
                end
                TUT_STEP3: begin
                    if (has_block) begin
                        step             <= TUT_STEP4;
                        close_shop_pulse <= 1'b1;
                    end
                end
                TUT_STEP4: begin
                    if (mouse_click && mouse_on_ok)
                        step <= TUT_DONE;
                end
                default: step <= TUT_DONE;
            endcase
        end
    end

    reg [6:0] box_l, box_r;
    reg [5:0] box_t, box_b;
    always @(*) begin
        case (step)
            TUT_STEP1: begin box_l = 7'd10; box_r = 7'd85; box_t = 6'd16; box_b = 6'd48; end
            TUT_STEP2,
            TUT_STEP3: begin box_l = 7'd0;  box_r = 7'd36; box_t = 6'd14; box_b = 6'd62; end
            TUT_STEP4: begin box_l = 7'd4;  box_r = 7'd91; box_t = 6'd14; box_b = 6'd59; end
            default:   begin box_l = 7'd0;  box_r = 7'd0;  box_t = 6'd0;  box_b = 6'd0;  end
        endcase
        tutorial_pixel = tutorial_active &&
                         x >= box_l && x <= box_r &&
                         y >= box_t && y <= box_b;
    end

    reg [6:0] txt_x;
    reg [5:0] txt_y;
    reg [159:0] line_str;
    reg is_accent_line;
    always @(*) begin
        txt_x          = 7'd2;
        txt_y          = 6'd16;
        line_str       = "                    ";
        is_accent_line = 1'b0;
        case (step)
            TUT_STEP1: begin
                if (y >= 6'd20 && y < 6'd25) begin
                    txt_x = 7'd18; txt_y = 6'd20;
                    line_str = "TO GET STARTED,     ";
                end
                else if (y >= 6'd29 && y < 6'd34) begin
                    txt_x = 7'd18; txt_y = 6'd29;
                    line_str = "CLICK ON $ TO       ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd38 && y < 6'd43) begin
                    txt_x = 7'd18; txt_y = 6'd38;
                    line_str = "ENTER THE SHOP      ";
                end
            end
            TUT_STEP2: begin
                if (y >= 6'd16 && y < 6'd21) begin
                    txt_x = 7'd2; txt_y = 6'd16;
                    line_str = "PUSH < >            ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd23 && y < 6'd28) begin
                    txt_x = 7'd2; txt_y = 6'd23;
                    line_str = "OR MOUSE            ";
                end
                else if (y >= 6'd30 && y < 6'd35) begin
                    txt_x = 7'd2; txt_y = 6'd30;
                    line_str = "2 BROWSE            ";
                end
                else if (y >= 6'd40 && y < 6'd45) begin
                    txt_x = 7'd2; txt_y = 6'd40;
                    line_str = "GET UR              ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd47 && y < 6'd52) begin
                    txt_x = 7'd2; txt_y = 6'd47;
                    line_str = "1ST                 ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd54 && y < 6'd59) begin
                    txt_x = 7'd2; txt_y = 6'd54;
                    line_str = "TURRET!             ";
                    is_accent_line = 1'b1;
                end
            end
            TUT_STEP3: begin
                if (y >= 6'd18 && y < 6'd23) begin
                    txt_x = 7'd2; txt_y = 6'd18;
                    line_str = "AND GET             ";
                end
                else if (y >= 6'd27 && y < 6'd32) begin
                    txt_x = 7'd2; txt_y = 6'd27;
                    line_str = "YOUR 1ST            ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd36 && y < 6'd41) begin
                    txt_x = 7'd2; txt_y = 6'd36;
                    line_str = "BLOCK!              ";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd45 && y < 6'd50) begin
                    txt_x = 7'd2; txt_y = 6'd45;
                    line_str = "(P2-3)              ";
                end
            end
            TUT_STEP4: begin
                if (y >= 6'd17 && y < 6'd22) begin
                    txt_x = 7'd8; txt_y = 6'd17;
                    line_str = "TURRETS GO ON BLOCKS";
                    is_accent_line = 1'b1;
                end
                else if (y >= 6'd25 && y < 6'd30) begin
                    txt_x = 7'd8; txt_y = 6'd25;
                    line_str = "BUILD A LONG PATH TO";
                end
                else if (y >= 6'd33 && y < 6'd38) begin
                    txt_x = 7'd8; txt_y = 6'd33;
                    line_str = "STOP ENEMIES        ";
                end
                else if (y >= 6'd41 && y < 6'd46) begin
                    txt_x = 7'd8; txt_y = 6'd41;
                    line_str = "REACHING BASE!      ";
                end
                else if (y >= 6'd50 && y < 6'd55) begin
                    if (x < 7'd56) begin
                        txt_x = 7'd8; txt_y = 6'd50;
                        line_str = "GOODLUCK!           ";
                        is_accent_line = 1'b1;
                    end
                    else begin
                        txt_x = 7'd68; txt_y = 6'd50;
                        line_str = "OK!                 ";
                    end
                end
            end
            default: begin end
        endcase
    end

    wire [6:0] off_x  = x - txt_x;
    wire [4:0] char_i = off_x / 4;
    wire [1:0] col    = off_x % 4;
    wire [5:0] row    = y - txt_y;
    wire [7:0] ch     = (x >= txt_x && char_i < 20) ?
                        line_str[159 - char_i * 8 -: 8] : " ";
    reg [14:0] glyph;
    always @(*) begin
        case (ch)
            "A": glyph = 15'b010_101_111_101_101;
            "B": glyph = 15'b110_101_110_101_110;
            "C": glyph = 15'b111_100_100_100_111;
            "D": glyph = 15'b110_101_101_101_110;
            "E": glyph = 15'b111_100_110_100_111;
            "F": glyph = 15'b111_100_110_100_100;
            "G": glyph = 15'b111_100_101_101_111;
            "H": glyph = 15'b101_101_111_101_101;
            "I": glyph = 15'b111_010_010_010_111;
            "K": glyph = 15'b101_101_110_101_101;
            "L": glyph = 15'b100_100_100_100_111;
            "M": glyph = 15'b101_111_111_101_101;
            "N": glyph = 15'b101_111_111_111_101;
            "O": glyph = 15'b111_101_101_101_111;
            "P": glyph = 15'b111_101_111_100_100;
            "R": glyph = 15'b110_101_110_101_101;
            "S": glyph = 15'b111_100_111_001_111;
            "T": glyph = 15'b111_010_010_010_010;
            "U": glyph = 15'b101_101_101_101_111;
            "W": glyph = 15'b101_101_111_111_101; // Added W glyph
            "Y": glyph = 15'b101_101_010_010_010;
            "$": glyph = 15'b011_110_111_011_110;
            "1": glyph = 15'b010_110_010_010_111;
            "2": glyph = 15'b111_001_111_100_111;
            "3": glyph = 15'b111_001_111_001_111;
            "!": glyph = 15'b010_010_010_000_010;
            ",": glyph = 15'b000_000_000_010_100;
            ".": glyph = 15'b000_000_000_000_010;
            "-": glyph = 15'b000_000_111_000_000;
            "<": glyph = 15'b001_011_111_011_001; // Corrected Left-facing triangle
            ">": glyph = 15'b100_110_111_110_100; // Corrected Right-facing triangle
            "(": glyph = 15'b001_010_010_010_001;
            ")": glyph = 15'b100_010_010_010_100;
            default: glyph = 15'd0;
        endcase
    end
    wire txt_pixel = x >= txt_x && char_i < 20 && col < 3 && row < 5 &&
                     glyph[14 - row * 3 - col];

    always @(*) begin
        oled_colour = 16'h0863;
        if (tutorial_pixel) begin
            if (x == box_l || x == box_r || y == box_t || y == box_b)
                oled_colour = 16'h567F;
            else if (txt_pixel)
                oled_colour = is_accent_line ? 16'hFEA0 : 16'hFFFF;
            else if (pixel_on_ok) begin
                if (x == 7'd58 || x == 7'd88 || y == 6'd48 || y == 6'd57)
                    oled_colour = mouse_on_ok ? 16'hFFFF : 16'h3666;
                else
                    oled_colour = mouse_on_ok ? (mouse_left ? 16'h0522 : 16'h1C49) : 16'h0A65;
            end
        end
    end
endmodule


// Multi-screen Pause Modal: PAUSED -> CONTROLS ("instructions") or CONFIRM? (YES / NO)
module menu_confirmation(
    input basys_clock, reset, is_running, game_state, open_request,
    input [6:0] mouse_x, input [5:0] mouse_y,
    input mouse_left, mouse_click, input [12:0] my_pixel_index,
    output active, output reg restart_game = 0,
    output dialog_pixel, output reg [15:0] oled_colour
);
    localparam [1:0] STATE_CLOSED   = 2'd0,
                     STATE_PAUSED   = 2'd1,
                     STATE_CONTROLS = 2'd2,
                     STATE_CONFIRM  = 2'd3;

    reg [1:0] state = STATE_CLOSED;
    assign active = (state != STATE_CLOSED);

    wire [6:0] x = my_pixel_index % 96;
    wire [5:0] y = my_pixel_index / 96;

    localparam [6:0] MOD_L = 7'd7,  MOD_R = 7'd88;
    localparam [5:0] MOD_T = 6'd8,  MOD_B = 6'd58;

    assign dialog_pixel = is_running && game_state && active &&
                          x >= MOD_L && x <= MOD_R &&
                          y >= MOD_T && y <= MOD_B;

    wire pixel_on_close = dialog_pixel &&
                          (state == STATE_PAUSED || state == STATE_CONTROLS) &&
                          x >= 7'd80 && x <= 7'd86 && y >= 6'd10 && y <= 6'd16;
    wire close_x_glyph  = x >= 7'd81 && x <= 7'd85 && y >= 6'd11 && y <= 6'd15 &&
                          ((x - 7'd81 == y - 6'd11) || (x - 7'd81 == 6'd15 - y));
    wire mouse_on_close = (state == STATE_PAUSED || state == STATE_CONTROLS) &&
                          mouse_x >= 7'd80 && mouse_x <= 7'd86 &&
                          mouse_y >= 6'd10 && mouse_y <= 6'd16;

    wire mouse_on_top_menu = mouse_x > 7'd0 && mouse_x < 7'd12 &&
                             mouse_y > 6'd0 && mouse_y < 6'd12;

    wire pixel_on_ctrl_btn = (state == STATE_PAUSED) &&
                             x >= 7'd22 && x <= 7'd73 && y >= 6'd24 && y <= 6'd36 &&
                             !((x == 7'd22 || x == 7'd73) && (y == 6'd24 || y == 6'd36));
    wire mouse_on_ctrl_btn = (state == STATE_PAUSED) &&
                             mouse_x >= 7'd22 && mouse_x <= 7'd73 &&
                             mouse_y >= 6'd24 && mouse_y <= 6'd36;

    wire pixel_on_exit_btn = (state == STATE_PAUSED) &&
                             x >= 7'd22 && x <= 7'd73 && y >= 6'd41 && y <= 6'd53 &&
                             !((x == 7'd22 || x == 7'd73) && (y == 6'd41 || y == 6'd53));
    wire mouse_on_exit_btn = (state == STATE_PAUSED) &&
                             mouse_x >= 7'd22 && mouse_x <= 7'd73 &&
                             mouse_y >= 6'd41 && mouse_y <= 6'd53;

    wire pixel_on_yes_btn = (state == STATE_CONFIRM) &&
                            x >= 7'd16 && x <= 7'd44 && y >= 6'd36 && y <= 6'd50 &&
                            !((x == 7'd16 || x == 7'd44) && (y == 6'd36 || y == 6'd50));
    wire mouse_on_yes_btn = (state == STATE_CONFIRM) &&
                            mouse_x >= 7'd16 && mouse_x <= 7'd44 &&
                            mouse_y >= 6'd36 && mouse_y <= 6'd50;

    wire pixel_on_no_btn  = (state == STATE_CONFIRM) &&
                            x >= 7'd51 && x <= 7'd79 && y >= 6'd36 && y <= 6'd50 &&
                            !((x == 7'd51 || x == 7'd79) && (y == 6'd36 || y == 6'd50));
    wire mouse_on_no_btn  = (state == STATE_CONFIRM) &&
                            mouse_x >= 7'd51 && mouse_x <= 7'd79 &&
                            mouse_y >= 6'd36 && mouse_y <= 6'd50;

    always @(posedge basys_clock) begin
        if (reset || !is_running || !game_state) begin
            state        <= STATE_CLOSED;
            restart_game <= 1'b0;
        end
        else if (!restart_game) begin
            case (state)
                STATE_CLOSED: begin
                    if (open_request)
                        state <= STATE_PAUSED;
                end
                STATE_PAUSED: begin
                    if (mouse_click) begin
                        if (mouse_on_close || mouse_on_top_menu)
                            state <= STATE_CLOSED;
                        else if (mouse_on_ctrl_btn)
                            state <= STATE_CONTROLS;
                        else if (mouse_on_exit_btn)
                            state <= STATE_CONFIRM;
                    end
                end
                STATE_CONTROLS: begin
                    if (mouse_click && mouse_on_close)
                        state <= STATE_PAUSED;
                end
                STATE_CONFIRM: begin
                    if (mouse_click) begin
                        if (mouse_on_yes_btn) begin
                            restart_game <= 1'b1;
                            state        <= STATE_CLOSED;
                        end
                        else if (mouse_on_no_btn)
                            state <= STATE_PAUSED;
                    end
                end
            endcase
        end
    end

    reg [6:0] mod_text_x;
    reg [5:0] mod_text_y;
    reg [151:0] mod_line_str;
    reg is_keybind_prefix;
    always @(*) begin
        mod_text_x        = 7'd10;
        mod_text_y        = 6'd11;
        mod_line_str      = "                   ";
        is_keybind_prefix = 1'b0;
        case (state)
            STATE_PAUSED: begin
                if (y >= 6'd11 && y < 6'd16) begin
                    mod_text_x   = 7'd36;
                    mod_text_y   = 6'd11;
                    mod_line_str = "PAUSED             ";
                end
                else if (y >= 6'd28 && y < 6'd33) begin
                    mod_text_x   = 7'd32;
                    mod_text_y   = 6'd28;
                    mod_line_str = "CONTROLS           ";
                end
                else if (y >= 6'd45 && y < 6'd50) begin
                    mod_text_x   = 7'd40;
                    mod_text_y   = 6'd45;
                    mod_line_str = "EXIT               ";
                end
            end
            STATE_CONTROLS: begin
                if (y >= 6'd11 && y < 6'd16) begin
                    mod_text_x   = 7'd30;
                    mod_text_y   = 6'd11;
                    mod_line_str = "CONTROLS           ";
                end
                else if (y >= 6'd21 && y < 6'd26) begin
                    mod_text_x        = 7'd10;
                    mod_text_y        = 6'd21;
                    mod_line_str      = "LEFT-CLICK: SELECT ";
                    is_keybind_prefix = (x < 7'd54);
                end
                else if (y >= 6'd30 && y < 6'd35) begin
                    mod_text_x        = 7'd10;
                    mod_text_y        = 6'd30;
                    mod_line_str      = "RIGHT-CLICK:CANCEL/";
                    is_keybind_prefix = (x < 7'd58);
                end
                else if (y >= 6'd38 && y < 6'd43) begin
                    mod_text_x   = 7'd30;
                    mod_text_y   = 6'd38;
                    mod_line_str = "PICKUP(TURRET)     ";
                end
                else if (y >= 6'd48 && y < 6'd53) begin
                    mod_text_x        = 7'd10;
                    mod_text_y        = 6'd48;
                    mod_line_str      = "WHEEL: ROTATE      ";
                    is_keybind_prefix = (x < 7'd34);
                end
            end
            STATE_CONFIRM: begin
                if (y >= 6'd19 && y < 6'd24) begin
                    mod_text_x   = 7'd32;
                    mod_text_y   = 6'd19;
                    mod_line_str = "CONFIRM?           ";
                end
                else if (y >= 6'd41 && y < 6'd46) begin
                    if (x < 7'd48) begin
                        mod_text_x   = 7'd25;
                        mod_text_y   = 6'd41;
                        mod_line_str = "YES                ";
                    end
                    else begin
                        mod_text_x   = 7'd61;
                        mod_text_y   = 6'd41;
                        mod_line_str = "NO                 ";
                    end
                end
            end
            default: begin end
        endcase
    end

    wire [6:0] mod_off_x  = x - mod_text_x;
    wire [4:0] mod_char_i = mod_off_x / 4;
    wire [1:0] mod_col    = mod_off_x % 4;
    wire [5:0] mod_row    = y - mod_text_y;
    wire [7:0] mod_char   = (x >= mod_text_x && mod_char_i < 19) ?
                            mod_line_str[151 - mod_char_i * 8 -: 8] : " ";
    reg [14:0] mod_glyph;
    always @(*) begin
        case (mod_char)
            "A": mod_glyph = 15'b010_101_111_101_101;
            "B": mod_glyph = 15'b110_101_110_101_110;
            "C": mod_glyph = 15'b111_100_100_100_111;
            "D": mod_glyph = 15'b110_101_101_101_110;
            "E": mod_glyph = 15'b111_100_110_100_111;
            "F": mod_glyph = 15'b111_100_110_100_100;
            "G": mod_glyph = 15'b111_100_101_101_111;
            "H": mod_glyph = 15'b101_101_111_101_101;
            "I": mod_glyph = 15'b111_010_010_010_111;
            "K": mod_glyph = 15'b101_101_110_101_101;
            "L": mod_glyph = 15'b100_100_100_100_111;
            "M": mod_glyph = 15'b101_111_111_101_101;
            "N": mod_glyph = 15'b101_111_111_111_101;
            "O": mod_glyph = 15'b111_101_101_101_111;
            "P": mod_glyph = 15'b111_101_111_100_100;
            "R": mod_glyph = 15'b110_101_110_101_101;
            "S": mod_glyph = 15'b111_100_111_001_111;
            "T": mod_glyph = 15'b111_010_010_010_010;
            "U": mod_glyph = 15'b101_101_101_101_111;
            "W": mod_glyph = 15'b101_101_111_111_101;
            "X": mod_glyph = 15'b101_101_010_101_101;
            "Y": mod_glyph = 15'b101_101_010_010_010;
            "-": mod_glyph = 15'b000_000_111_000_000;
            ":": mod_glyph = 15'b000_010_000_010_000;
            "/": mod_glyph = 15'b001_001_010_100_100;
            "(": mod_glyph = 15'b001_010_010_010_001;
            ")": mod_glyph = 15'b100_010_010_010_100;
            "?": mod_glyph = 15'b111_001_011_000_010;
            default: mod_glyph = 15'd0;
        endcase
    end
    wire mod_text_pixel = x >= mod_text_x && mod_char_i < 19 &&
                          mod_col < 3 && mod_row < 5 &&
                          mod_glyph[14 - mod_row * 3 - mod_col];

    always @(*) begin
        oled_colour = 16'h0863;
        if (dialog_pixel) begin
            if (x == MOD_L || x == MOD_R || y == MOD_T || y == MOD_B ||
                (state != STATE_CONFIRM && y == 6'd17))
                oled_colour = (state == STATE_CONFIRM) ? 16'hFEA0 : 16'h567F;
            else if (pixel_on_close) begin
                if (close_x_glyph)
                    oled_colour = 16'hFFFF;
                else if (x == 7'd80 || x == 7'd86 || y == 6'd10 || y == 6'd16)
                    oled_colour = mouse_on_close ? 16'hF986 : 16'hA534;
                else
                    oled_colour = mouse_on_close ? 16'h6000 : 16'h18E5;
            end
            else if (mod_text_pixel) begin
                if (state == STATE_CONFIRM && y < 6'd26)
                    oled_colour = 16'hFEA0;
                else if ((state != STATE_CONFIRM && y < 6'd17) || is_keybind_prefix)
                    oled_colour = 16'h567F;
                else
                    oled_colour = 16'hFFFF;
            end
            else if (pixel_on_ctrl_btn) begin
                if (x == 7'd22 || x == 7'd73 || y == 6'd24 || y == 6'd36 ||
                    ((x == 7'd23 || x == 7'd72) && (y == 6'd25 || y == 6'd35)))
                    oled_colour = mouse_on_ctrl_btn ? 16'hFFFF : 16'h567F;
                else
                    oled_colour = mouse_on_ctrl_btn ? (mouse_left ? 16'h0A65 : 16'h2596) : 16'h136D;
            end
            else if (pixel_on_exit_btn) begin
                if (x == 7'd22 || x == 7'd73 || y == 6'd41 || y == 6'd53 ||
                    ((x == 7'd23 || x == 7'd72) && (y == 6'd42 || y == 6'd52)))
                    oled_colour = mouse_on_exit_btn ? 16'hFFFF : 16'hF986;
                else
                    oled_colour = mouse_on_exit_btn ? (mouse_left ? 16'h3000 : 16'hB000) : 16'h4800;
            end
            else if (pixel_on_yes_btn) begin
                if (x == 7'd16 || x == 7'd44 || y == 6'd36 || y == 6'd50 ||
                    ((x == 7'd17 || x == 7'd43) && (y == 6'd37 || y == 6'd49)))
                    oled_colour = mouse_on_yes_btn ? 16'hFFFF : 16'hF986;
                else
                    oled_colour = mouse_on_yes_btn ? (mouse_left ? 16'h3800 : 16'hC000) : 16'h5000;
            end
            else if (pixel_on_no_btn) begin
                if (x == 7'd51 || x == 7'd79 || y == 6'd36 || y == 6'd50 ||
                    ((x == 7'd52 || x == 7'd78) && (y == 6'd37 || y == 6'd49)))
                    oled_colour = mouse_on_no_btn ? 16'hFFFF : 16'h3666;
                else
                    oled_colour = mouse_on_no_btn ? (mouse_left ? 16'h0522 : 16'h1C49) : 16'h0A65;
            end
            else if (state != STATE_CONFIRM && y < 6'd17)
                oled_colour = 16'h10A5;
        end
    end
endmodule


// Shared tooltip for powerups, tetromino blocks, and the turret.
module item_tooltip(input is_running, input [3:0] item_id, input is_tetris,
                    input [13:0] item_price, input [1:0] owned_count, input [12:0] my_pixel_index,
                    output tooltip_pixel, output reg [15:0] tooltip_colour);
    wire [6:0] x = my_pixel_index % 96;
    wire [6:0] y = my_pixel_index / 96;
    wire [6:0] panel_x_left = 14;
    wire [6:0] panel_x_right = 62;
    wire [6:0] panel_y_up = 15;
    wire [6:0] panel_y_down = 39;
    wire [6:0] text_x_left = panel_x_left + 7'd3;
    wire [6:0] title_y_up = panel_y_up + 7'd3;
    wire [6:0] divider_y = panel_y_up + 7'd9;
    wire item_valid = item_id >= 1 && (is_tetris ? item_id <= 8 : item_id <= 3);
    assign tooltip_pixel = is_running && item_valid &&
                           x >= panel_x_left && x <= panel_x_right &&
                           y >= panel_y_up && y <= panel_y_down;

    reg [1:0] line_number;
    reg [6:0] text_y_up;
    always @(*) begin
        line_number = 0;
        text_y_up = title_y_up;
        if (y >= 33) begin
            line_number = 2;
            text_y_up = 33;
        end
        else if (y >= 26) begin
            line_number = 1;
            text_y_up = 26;
        end
    end
    reg [87:0] line_text;
    always @(*) begin
        line_text = "           ";
        case (line_number)
            0: begin
                if (is_tetris) begin
                    case (item_id)
                        1: line_text = "I BLOCK    ";
                        2: line_text = "J BLOCK    ";
                        3: line_text = "L BLOCK    ";
                        4: line_text = "O BLOCK    ";
                        5: line_text = "S BLOCK    ";
                        6: line_text = "T BLOCK    ";
                        7: line_text = "Z BLOCK    ";
                        8: line_text = "TURRET     ";
                        default: line_text = "           ";
                    endcase
                end
                else begin
                    case (item_id)
                        1: line_text = "FREEZE     ";
                        2: line_text = "BOMB       ";
                        3: line_text = "COIN BOOST ";
                        default: line_text = "           ";
                    endcase
                end
            end
            1: line_text = "OWNED 0/3  ";
            2: line_text = "COST 0000  ";
            default: line_text = "           ";
        endcase
    end
    wire [6:0] text_offset_x = x - text_x_left;
    wire [3:0] letter_number = text_offset_x / 4;
    wire [1:0] letter_column = text_offset_x % 4;
    wire [6:0] letter_row = y - text_y_up;
    reg [7:0] letter;
    always @(*) begin
        letter = " ";
        if (letter_number < 11)
            letter = line_text[87 - letter_number * 8 -: 8];
        if (line_number == 1 && letter_number == 6)
            letter = "0" + owned_count;
        else if (line_number == 2) begin
            case (letter_number)
                5: letter = item_price >= 1000 ? "0" + (item_price / 1000) % 10 : " ";
                6: letter = item_price >= 100 ? "0" + (item_price / 100) % 10 : " ";
                7: letter = item_price >= 10 ? "0" + (item_price / 10) % 10 : " ";
                8: letter = "0" + item_price % 10;
                default: begin end
            endcase
        end
    end
    reg [14:0] letter_bitmap;
    always @(*) begin
        case (letter)
            "A": letter_bitmap = 15'b010_101_111_101_101;
            "B": letter_bitmap = 15'b110_101_110_101_110;
            "C": letter_bitmap = 15'b111_100_100_100_111;
            "D": letter_bitmap = 15'b110_101_101_101_110;
            "E": letter_bitmap = 15'b111_100_110_100_111;
            "F": letter_bitmap = 15'b111_100_110_100_100;
            "G": letter_bitmap = 15'b111_100_101_101_111;
            "H": letter_bitmap = 15'b101_101_111_101_101;
            "I": letter_bitmap = 15'b111_010_010_010_111;
            "J": letter_bitmap = 15'b111_001_001_101_111;
            "K": letter_bitmap = 15'b101_101_110_101_101;
            "L": letter_bitmap = 15'b100_100_100_100_111;
            "M": letter_bitmap = 15'b101_111_111_101_101;
            "N": letter_bitmap = 15'b101_111_111_111_101;
            "O": letter_bitmap = 15'b111_101_101_101_111;
            "P": letter_bitmap = 15'b111_101_111_100_100;
            "Q": letter_bitmap = 15'b111_101_101_111_001;
            "R": letter_bitmap = 15'b110_101_110_101_101;
            "S": letter_bitmap = 15'b111_100_111_001_111;
            "T": letter_bitmap = 15'b111_010_010_010_010;
            "U": letter_bitmap = 15'b101_101_101_101_111;
            "V": letter_bitmap = 15'b101_101_101_101_010;
            "W": letter_bitmap = 15'b101_101_111_111_101;
            "X": letter_bitmap = 15'b101_101_010_101_101;
            "Y": letter_bitmap = 15'b101_101_010_010_010;
            "Z": letter_bitmap = 15'b111_001_010_100_111;
            "/": letter_bitmap = 15'b001_001_010_100_100;
            "0": letter_bitmap = 15'b111_101_101_101_111;
            "1": letter_bitmap = 15'b010_110_010_010_111;
            "2": letter_bitmap = 15'b111_001_111_100_111;
            "3": letter_bitmap = 15'b111_001_111_001_111;
            "4": letter_bitmap = 15'b101_101_111_001_001;
            "5": letter_bitmap = 15'b111_100_111_001_111;
            "6": letter_bitmap = 15'b111_100_111_101_111;
            "7": letter_bitmap = 15'b111_001_010_010_010;
            "8": letter_bitmap = 15'b111_101_111_101_111;
            "9": letter_bitmap = 15'b111_101_111_001_111;
            default: letter_bitmap = 0;
        endcase
    end
    wire text_pixel = x >= text_x_left && letter_number < 11 && letter_column < 3 && letter_row < 5 &&
                      letter_bitmap[14 - letter_row * 3 - letter_column];
    always @(*) begin
        tooltip_colour = 16'b00010_001000_00110;
        if (x == panel_x_left || x == panel_x_right || y == panel_y_up || y == panel_y_down || y == divider_y)
            tooltip_colour = 16'b01010_110001_11111;
        else if (text_pixel)
            tooltip_colour = line_number == 0 ? 16'b01010_110001_11111 : 16'b11111_111111_11111;
        else if (y < divider_y)
            tooltip_colour = 16'b01000_010000_01000;
    end
endmodule