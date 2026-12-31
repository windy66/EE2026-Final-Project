`timescale 1ns / 1ps

module game_logic #(
    parameter integer CLOCK_HZ = 100_000_000,
    parameter integer BUILD_SECONDS = 60,
    parameter [13:0] FREEZE_PRICE = 14'd25, BOMB_PRICE = 14'd40, BOOST_PRICE = 14'd30,
                     I_PRICE = 14'd20, J_PRICE = 14'd10, L_PRICE = 14'd10, O_PRICE = 14'd15,
                     S_PRICE = 14'd5, T_PRICE = 14'd15, Z_PRICE = 14'd5, TURRET_PRICE = 14'd25,

    parameter [13:0] TURRET_PRICE_STEP = 14'd50,
    parameter [13:0] MAX_TURRET_PRICE = 14'd999,
    parameter integer MAX_TURRETS = 4,
    parameter integer ENEMIES = 8,
    parameter integer KILL_BITS = (ENEMIES <= 1) ? 1 : $clog2(ENEMIES + 1)
)(
    input clk, reset, is_running,
    input request_wave, build_busy, pause_build,
    input placement_ok, input [3:0] placement_item,
    input turret_pickup_ok,
    input cancel_selection,
    input purchase_request, input [3:0] purchase_item,
    input select_owned, input purchase_is_tetris,
    input wave_powerup_click, input [2:0] wave_powerup_item,
    input [ENEMIES-1:0] enemy_entered_Mask,
    input [ENEMIES*7-1:0] enemy_cell_bus,
    input [KILL_BITS-1:0] kill_count,
    input wave_done, base_destroyed,
    output reg purchase_ack,
    output reg game_state,
    output reg wave_start,
    output reg [3:0] selected_tetris,
    output reg [13:0] item_counts,
    output reg [15:0] tetris_counts,
    output [41:0] shop_prices,
    output [111:0] tetris_prices,
    output reg coin_boost_active,
    output reg freeze_pulse,
    output reg bomb_pulse,
    output reg [13:0] coin_balance,
    output reg [6:0] level_number,
    output reg coin_alert_toggle,
    output [5:0] mode_seconds_left,
    output reg [11:0] LED
);
    localparam integer SAFE_SECONDS = BUILD_SECONDS < 1 ? 1 :
                                      BUILD_SECONDS > 60 ? 60 : BUILD_SECONDS;
    reg [31:0] second_counter;
    reg [5:0] seconds_left;
    reg leave_pending;
    wire second_tick = second_counter == CLOCK_HZ - 1;
    wire new_purchase = purchase_request != purchase_ack;

    wire purchase_valid = purchase_item >= 1 &&
                          (purchase_is_tetris ? purchase_item <= 8 : purchase_item <= 3);
    wire [15:0] active_counts = purchase_is_tetris ? tetris_counts : {2'd0, item_counts};
    wire [1:0] purchase_count = purchase_valid ?
                                active_counts[(purchase_item - 1'b1) * 2 +: 2] : 2'd0;
    wire [13:0] purchase_price = !purchase_valid ? 14'd0 :
                                 purchase_is_tetris ? tetris_prices[(purchase_item - 1'b1) * 14 +: 14] :
                                 shop_prices[(purchase_item - 1'b1) * 14 +: 14];

    wire placement_valid = placement_item >= 1 && placement_item <= 8;
    wire [1:0] placement_count = placement_valid ?
                                 tetris_counts[(placement_item - 1'b1) * 2 +: 2] : 2'd0;
    

    wire [15:0] kill_reward = coin_boost_active ? (kill_count * 16'd10) : (kill_count * 16'd5);
    wire [15:0] wave_reward = wave_done ? (coin_boost_active ? 16'd10 : 16'd5) : 16'd0;
    wire [15:0] reward_total = {2'd0, coin_balance} + kill_reward + wave_reward;

    wire ending_build = !pause_build && (request_wave || leave_pending ||
                        (second_tick && seconds_left <= 1));

    // Turret scaling code:
    reg [2:0] turrets_purchased;
    reg [13:0] current_turret_price;

    assign shop_prices = {BOOST_PRICE, BOMB_PRICE, FREEZE_PRICE};
    assign tetris_prices = {current_turret_price, Z_PRICE, T_PRICE, S_PRICE,
                            O_PRICE, L_PRICE, J_PRICE, I_PRICE};
    assign mode_seconds_left = game_state ? seconds_left : 6'd0;

    always @(*) begin
        LED = 0;
        if (is_running && game_state && !base_destroyed) begin
            if (seconds_left <= 10)
                LED = (12'd1 << seconds_left) - 1'b1;
            else
                LED = 12'hfff >> ((60 - seconds_left) / 5);
        end
    end
    
    always @(*) begin
        // TURRET PRICE SCALING
        current_turret_price = TURRET_PRICE;
    
        if (turrets_purchased != 0)
            current_turret_price =
                TURRET_PRICE +
                (turrets_purchased * TURRET_PRICE_STEP);
    
        if (current_turret_price > MAX_TURRET_PRICE)
            current_turret_price = MAX_TURRET_PRICE;
    end

    
    always @(posedge clk) begin
        wave_start <= 0; 
        freeze_pulse <= 0;
        bomb_pulse <= 0;
        

        if (reset || !is_running) begin
            purchase_ack <= 0;
            game_state <= 1;
            wave_start <= 0;
            selected_tetris <= 0;
            item_counts <= 0;
            tetris_counts <= 0;
            coin_boost_active <= 0;
            coin_balance <= 14'd75;
            level_number <= 7'd1;
            coin_alert_toggle <= 0;
            second_counter <= 0;
            seconds_left <= SAFE_SECONDS;
            leave_pending <= 0;
            turrets_purchased <= 0;

        end else begin
            if (new_purchase)
                purchase_ack <= purchase_request;

            if (cancel_selection  && !turret_pickup_ok) begin
                selected_tetris <= 0;
                //spike_selected <= 0;
            end

            if (base_destroyed) begin
                selected_tetris <= 0;
                //spike_selected <= 0;
                leave_pending <= 0;
            end else if (game_state) begin
                if (!pause_build) begin
                    if (second_tick) begin
                        second_counter <= 0;
                        if (seconds_left != 0)
                            seconds_left <= seconds_left - 1'b1;
                    end else second_counter <= second_counter + 1'b1;
                end
                
                if (ending_build)
                    leave_pending <= 1;

                if (placement_ok && placement_valid && placement_count != 0) begin
                    tetris_counts[(placement_item - 1'b1) * 2 +: 2] <= placement_count - 1'b1;
                    selected_tetris <= 0;
                    
                end else if (turret_pickup_ok) begin
                    if (tetris_counts[15:14] < 2'd3)
                        tetris_counts[15:14] <= tetris_counts[15:14] + 1'b1;
                    selected_tetris <= 4'd8;
                    //spike_selected <= 0;
                    
                end else if (!build_busy && !ending_build && new_purchase && purchase_valid) begin
                    if (select_owned) begin
                        if (purchase_is_tetris && purchase_count != 0) begin
                            selected_tetris <= (selected_tetris == purchase_item) ? 4'd0 : purchase_item;
                        end
                        // Freeze and Bomb activate during waves. Boost may be
                        // armed here for the next wave, or during a wave.
                        else if (!purchase_is_tetris && purchase_item == 3 &&
                                 purchase_count != 0 && !coin_boost_active) begin
                            coin_boost_active <= 1;
                            item_counts[5:4] <= purchase_count - 1'b1;
                        end
                    end else if (purchase_count < 3 && coin_balance >= purchase_price) begin        
                        coin_balance <= coin_balance - purchase_price;
                         if (purchase_is_tetris) begin
                            tetris_counts[(purchase_item - 1'b1) * 2 +: 2]
                                <= purchase_count + 1'b1;
                    
                            if (purchase_item == 4'd8  && turrets_purchased < MAX_TURRETS)
                                turrets_purchased <= turrets_purchased + 1'b1;
                        end
                        else begin
                            item_counts[(purchase_item - 1'b1) * 2 +: 2]
                                <= purchase_count + 1'b1;
                        end
                        
                    end else begin
                        coin_alert_toggle <= !coin_alert_toggle;
                    end
                end

                if (ending_build && !build_busy && !placement_ok) begin
                    game_state <= 0;
                    wave_start <= 1;
                    selected_tetris <= 0;
                    leave_pending <= 0;
                    second_counter <= 0;
                end
            end else begin
                // Wave mode: handle clicking powerups on the left sidebar
                if (wave_powerup_click && wave_powerup_item >= 1 && wave_powerup_item <= 3) begin
                    if (item_counts[(wave_powerup_item - 1'b1) * 2 +: 2] != 0) begin
                        case (wave_powerup_item)
                            2'd1: begin
                                freeze_pulse <= 1;
                                item_counts[1:0] <= item_counts[1:0] - 1'b1;
                            end
                            2'd2: begin
                                bomb_pulse <= 1;
                                item_counts[3:2] <= item_counts[3:2] - 1'b1;
                            end
                            2'd3: begin
                                if (!coin_boost_active) begin
                                    coin_boost_active <= 1;
                                    item_counts[5:4] <= item_counts[5:4] - 1'b1;
                                end
                            end
                            default: begin end
                        endcase
                    end
                end

         

                if (kill_count != 0 || wave_done)
                    coin_balance <= reward_total > 9999 ? 14'd9999 : reward_total[13:0];

                if (wave_done) begin
                    game_state <= 1;
                    seconds_left <= SAFE_SECONDS;
                    second_counter <= 0;
                    leave_pending <= 0;
                    selected_tetris <= 0;
                    coin_boost_active <= 0;
                    if (level_number < 99)
                        level_number <= level_number + 1'b1;
                end
            end
        end
    end
endmodule