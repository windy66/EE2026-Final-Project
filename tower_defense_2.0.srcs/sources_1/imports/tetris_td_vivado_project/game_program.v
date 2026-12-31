`timescale 1ns / 1ps

module game_program #(
    parameter CLOCK_HZ=100000000, 
    parameter BUILD_SECONDS=60, 
    parameter GAME_HZ=60,
    parameter integer ENEMIES = 8,
    parameter integer TURRETS = 4
 )(input basys_clock, oled_clock, reset, is_running, input [1:0] difficulty,
  input rotate_press, cancel_press,
  input menu_left_press,
  input menu_right_press,
  input [6:0] mouse_x, input [5:0] mouse_y,
  input mouse_left, left_press, right_press, mouse_event, input [3:0] mouse_z,
  input SW, input [12:0] my_pixel_index, input frame_begin,
  output [15:0] oled_colour, output [7:0] SEG, output [3:0] AN,
  output restart_game, output [15:0] LED);

 wire game_reset = reset || !is_running;
 wire tick;
 td_tick_generator #(.CLOCK_HZ(CLOCK_HZ), .TICK_HZ(GAME_HZ)) ticks
  (.clk(basys_clock), .reset(game_reset), .tick(tick));

 wire game_state, wave_start, wave_done, base_destroyed;
 wire build_busy, placement_ok, turret_pickup_ok, invalid_pulse;
 wire [3:0] placement_item, selected_tetris;
 wire spike_selected = 1'b0;
 wire spike_place_request;
 wire [6:0] spike_place_tile;
 wire [5:0] item_counts;
 wire [15:0] tetris_counts;
 wire [41:0] shop_prices;
 wire [111:0] tetris_prices;
 wire [175:0] spike_uses = 176'd0;
 wire [ENEMIES-1:0] enemy_spike_damage, enemy_entered_Mask;
 wire [ENEMIES*7-1:0] enemy_cell_bus;
 wire coin_boost_active;
 
 wire freeze_pulse, bomb_pulse;
 wire freeze_active, bomb_active;
 wire [6:0] bomb_radius;
 wire [1:0] boost_glow;
 wire d_freeze_active, d_bomb_active, d_coin_boost_active;
 wire [6:0] d_bomb_radius;
 wire [1:0] d_boost_glow;
 
 wire [13:0] coin_balance;
 wire [6:0] level_number;
 wire [5:0] mode_seconds_left;
 wire [11:0] countdown_led;
 wire coin_alert_toggle, purchase_request, purchase_ack, select_owned, purchase_is_tetris;
 wire [3:0] purchase_item;
 wire wave_powerup_click;
 wire [1:0] wave_powerup_item;
 wire request_wave, ui_restart, menu_confirmation_active;
  
 localparam integer TARGET_BITS = (ENEMIES <= 1) ? 1 : $clog2(ENEMIES);
 localparam integer KILL_BITS = (ENEMIES <= 1) ? 1 : $clog2(ENEMIES + 1);
 wire [KILL_BITS-1:0] kill_count;
 
 wire [3:0] base_health;
 wire base_dmg_animation;
 
 wire build_active = is_running && game_state && !base_destroyed;
 wire wave_active  = is_running && !game_state && !base_destroyed;

 game_logic #(.CLOCK_HZ(CLOCK_HZ), .BUILD_SECONDS(BUILD_SECONDS), .MAX_TURRETS(TURRETS), .ENEMIES(ENEMIES)) economy
  (.clk(basys_clock), .reset(reset), .is_running(is_running),
   .request_wave(request_wave), .build_busy(build_busy), .pause_build(menu_confirmation_active),
   .placement_ok(placement_ok), .placement_item(placement_item),
   .turret_pickup_ok(turret_pickup_ok),
   .cancel_selection(right_press || cancel_press),
   .purchase_request(purchase_request), .purchase_item(purchase_item),
   .select_owned(select_owned), .purchase_is_tetris(purchase_is_tetris),
   .wave_powerup_click(wave_powerup_click), .wave_powerup_item({1'b0, wave_powerup_item}),
   .enemy_entered_Mask(enemy_entered_Mask), .enemy_cell_bus(enemy_cell_bus),
   .purchase_ack(purchase_ack),
   .kill_count(kill_count), .wave_done(wave_done), .base_destroyed(base_destroyed),
   .game_state(game_state), .wave_start(wave_start),
   .selected_tetris(selected_tetris), 
   .item_counts(item_counts), .tetris_counts(tetris_counts),
   .shop_prices(shop_prices), .tetris_prices(tetris_prices),
   .coin_boost_active(coin_boost_active),
   .freeze_pulse(freeze_pulse),
   .bomb_pulse(bomb_pulse), 
   .coin_balance(coin_balance), .level_number(level_number),
   .coin_alert_toggle(coin_alert_toggle),
   .mode_seconds_left(mode_seconds_left), .LED(countdown_led));

 wire [15:0] ui_colour;
 wire ui_pixel, mouse_over_ui;
 ui_renderer ui
  (.basys_clock(basys_clock), .reset(reset), .is_running(is_running),
   .game_state(game_state), .difficulty(difficulty), .my_pixel_index(my_pixel_index),
   .mouse_x(mouse_x), .mouse_y(mouse_y), .mouse_left(mouse_left),
   .mouse_click(left_press && !build_busy && !base_destroyed),
   .menu_left_press(menu_left_press),
   .menu_right_press(menu_right_press), .SW(SW),
   .coin_balance(coin_balance), .shop_prices(shop_prices),
   .coin_boost_active(d_coin_boost_active), .boost_glow(d_boost_glow),
   .item_counts(item_counts), 
   .tetris_counts(tetris_counts), .tetris_prices(tetris_prices),
   .selected_tetris(selected_tetris),
   .purchase_ack(purchase_ack), .coin_alert_toggle(coin_alert_toggle),
   .level_number(level_number), .mode_seconds_left(mode_seconds_left),
   .base_health(base_health), .purchase_request(purchase_request),
   .purchase_item(purchase_item), .select_owned(select_owned),
   .purchase_is_tetris(purchase_is_tetris),
   .wave_powerup_click(wave_powerup_click), .wave_powerup_item(wave_powerup_item),
   .return_to_wave(request_wave), .restart_game(ui_restart),
   .menu_confirmation_active(menu_confirmation_active),
   .oled_colour(ui_colour), .ui_pixel(ui_pixel), .mouse_over_ui(mouse_over_ui),
   .SEG(SEG), .AN(AN));

 wire [263:0] grid_data;
 wire [87:0] wall_map;
 wire [TURRETS*7-1:0] turret_cells;
 wire [TURRETS-1:0] turret_active;
 wire [1:0] held_rotation;
 wire ripple_start;
 wire [6:0] placed_ripple_x;
 wire [5:0] placed_ripple_y;
 wire [2:0] placed_ripple_block;
 wall_builder_control builder
  (.clk(basys_clock), .reset(game_reset), .build_active(build_active),
   .selected_item(selected_tetris), .spike_selected(spike_selected),
   .spike_uses(spike_uses),
   .mouse_x(mouse_x), .mouse_y(mouse_y),
   .left_press(left_press && !menu_confirmation_active),
   .right_press((right_press || cancel_press) && !menu_confirmation_active),
   .rotate_press(rotate_press && !menu_confirmation_active),
   .mouse_event(mouse_event && !menu_confirmation_active), .mouse_z(mouse_z),
   .ui_blocked(mouse_over_ui), .placement_ok(placement_ok),
   .placement_item(placement_item),
   .turret_pickup_ok(turret_pickup_ok),
   .spike_place_request(spike_place_request), .spike_place_tile(spike_place_tile),
   .busy(build_busy), .invalid_pulse(invalid_pulse),
   .grid_data(grid_data), .wall_map(wall_map), .turret_cells(turret_cells),
   .turret_active(turret_active), .held_rotation(held_rotation),
   .ripple_start(ripple_start), .ripple_x(placed_ripple_x),
   .ripple_y(placed_ripple_y), .ripple_block(placed_ripple_block));

 wire route_busy, route_done, path_valid;
 wire [87:0] reachable;
 wire [615:0] next_cell_bus;
 reg route_ready;
 shortest_path_module routes
  (.clk(basys_clock), .reset(game_reset), .start(wave_start), .wall_map(wall_map),
   .busy(route_busy), .done(route_done), .reachable(reachable),
   .next_cell_bus(next_cell_bus), .path_valid(path_valid));
 always @(posedge basys_clock) begin
  if(game_reset || wave_start) route_ready <= 0;
  else if(route_done) route_ready <= path_valid;
 end

 wire [ENEMIES*7-1:0] enemy_x_bus;
 wire [ENEMIES*6-1:0] enemy_y_bus;
 wire [ENEMIES*2-1:0] enemy_class_bus;
 wire [ENEMIES-1:0] enemy_active;
 wire [ENEMIES-1:0] enemy_blinking;
 
 wire [TURRETS-1:0] turret_animation;
 wire [TURRETS*2-1:0] turret_direction_bus;
 wire [TURRETS*7-1:0] projectile_x_bus;
 wire [TURRETS*6-1:0] projectile_y_bus;
 wire [TURRETS-1:0] projectile_active;
 
 wire [7:0] difficulty_level = {1'b0, level_number} + {5'd0, difficulty, 1'b0};
 wire [6:0] combat_level = difficulty_level > 127 ? 7'd127 : difficulty_level[6:0];

 td_combat #(
    .ENEMIES(ENEMIES),
    .TURRETS(TURRETS),
    .TARGET_BITS(TARGET_BITS),
    .KILL_BITS(KILL_BITS)
 ) combat (.clk(basys_clock), .reset(game_reset), .tick(tick), .wave_start(wave_start),
   .wave_active(wave_active), .level(combat_level), .path_ready(route_ready),
   .next_cell_bus(next_cell_bus), .turret_cells(turret_cells), .turret_active(turret_active),
   .enemy_spike_damage({ENEMIES{1'b0}}), .double_shot_active(1'b0),
   .shield_pulse(1'b0), .freeze_pulse(freeze_pulse), .freeze_active(freeze_active),
   .bomb_pulse(bomb_pulse), .repair_pulse(1'b0),
   .enemy_x_bus(enemy_x_bus), .enemy_y_bus(enemy_y_bus),
   .enemy_class_bus(enemy_class_bus),
   .enemy_cell_bus(enemy_cell_bus), .enemy_entered_Mask(enemy_entered_Mask),
   .enemy_active(enemy_active), .enemy_blinking(enemy_blinking),
   .turret_animation(turret_animation), .turret_direction_bus(turret_direction_bus),
   .projectile_x_bus(projectile_x_bus), .projectile_y_bus(projectile_y_bus),
   .projectile_active(projectile_active), .base_health(base_health),
   .base_destroyed(base_destroyed), .base_dmg_animation(base_dmg_animation),
   .wave_done(wave_done), .kill_count(kill_count));

 powerup_animation_control powerup_animations
  (.clk(basys_clock), .reset(game_reset || base_destroyed), .tick(tick),
   .wave_active(wave_active), .bomb_pulse(bomb_pulse), .coin_boost_active(coin_boost_active),
   .bomb_active(bomb_active), .bomb_radius(bomb_radius), .boost_glow(boost_glow));

 wire ripple_active;
 wire [6:0] ripple_radius, ripple_x;
 wire [5:0] ripple_y;
 wire [2:0] ripple_block;
 ripple_controller #(.CLOCK_HZ(CLOCK_HZ), .RIPPLE_HZ(60), .STEP_PIXELS(2), .MAX_RADIUS(120)) ripple
  (.basys_clock(basys_clock), .reset(game_reset), .clear(1'b0),
   .start(ripple_start), .start_x(placed_ripple_x), .start_y(placed_ripple_y),
   .start_block(placed_ripple_block), .ripple_active(ripple_active),
   .radius(ripple_radius), .origin_x(ripple_x), .origin_y(ripple_y), .ripple_block(ripple_block));

 localparam SCENE_WIDTH = 828;
 wire [SCENE_WIDTH-1:0] live_scene, display_scene;
 wire [263:0] d_grid;
 wire [87:0] d_invalid_cells;
 wire [87:0] d_wall;
 wire [175:0] d_spikes;
 
 wire [TURRETS*7-1:0] d_turret_cells;
 wire [ENEMIES*7-1:0] d_enemy_x;
 wire [TURRETS*7-1:0] d_projectile_x;

 wire [ENEMIES*6-1:0] d_enemy_y;
 wire [TURRETS*6-1:0] d_projectile_y;
 wire [ENEMIES*2-1:0] d_enemy_class;

 wire [TURRETS-1:0] d_turret_active;
 wire [TURRETS*2-1:0] d_turret_direction_bus;
 wire [ENEMIES-1:0] d_enemy_active;
 wire [ENEMIES-1:0] d_enemy_blinking;
 wire [TURRETS-1:0] d_turret_animation;
 wire [TURRETS-1:0] d_projectile_active;
 
 wire [3:0] d_base_health, d_selected;
 wire [1:0] d_rotation;
 wire [6:0] d_mouse_x, d_ripple_radius, d_ripple_x;
 wire [5:0] d_mouse_y, d_ripple_y;
 wire [2:0] d_ripple_block;
 wire d_base_destroyed, d_base_dmg, d_build, d_ui, d_ripple_active, d_spike_selected;

 assign live_scene = {grid_data, wall_map, spike_uses, spike_selected, turret_cells, turret_active,
  enemy_x_bus, enemy_y_bus, enemy_class_bus, enemy_active, enemy_blinking, turret_animation, turret_direction_bus,
  projectile_x_bus, projectile_y_bus, projectile_active, base_health, base_destroyed, base_dmg_animation,
  selected_tetris, held_rotation, mouse_x, mouse_y, build_active, mouse_over_ui,
  ripple_active, ripple_radius, ripple_x, ripple_y, ripple_block,
  freeze_active, bomb_active, bomb_radius, coin_boost_active, boost_glow};

 wall_frame_snapshot #(.WIDTH(SCENE_WIDTH)) frame_copy
  (.basys_clock(basys_clock), .reset(game_reset), .oled_clock(oled_clock),
   .oled_reset(game_reset), .frame_begin(frame_begin), .live_scene(live_scene), .display_scene(display_scene));

 assign {d_grid, d_wall, d_spikes, d_spike_selected, d_turret_cells, d_turret_active,
  d_enemy_x, d_enemy_y, d_enemy_class, d_enemy_active, d_enemy_blinking, d_turret_animation, d_turret_direction_bus,
  d_projectile_x, d_projectile_y, d_projectile_active, d_base_health, d_base_destroyed, d_base_dmg,
  d_selected, d_rotation, d_mouse_x, d_mouse_y, d_build, d_ui,
  d_ripple_active, d_ripple_radius, d_ripple_x, d_ripple_y, d_ripple_block,
  d_freeze_active, d_bomb_active, d_bomb_radius, d_coin_boost_active, d_boost_glow} = display_scene;

 wire [6:0] X;
 wire [5:0] Y;
 coordination coords(.my_pixel_index(my_pixel_index), .X(X), .Y(Y));
 wire [15:0] board_colour, cursor_colour, combat_colour, defeat_colour;
 wire cursor_pixel, combat_pixel;
 
 localparam TURRET_RANGE = 25;
 localparam BASE_CELL = 49;
 
 wall_scene_renderer #(
    .TURRET_RANGE(TURRET_RANGE),
    .BASE_CELL(BASE_CELL)
 ) board
  (.X(X), .Y(Y), .cursor_x(d_mouse_x), .cursor_y(d_mouse_y),
   .build_active(d_build), .selected_item(d_selected),
   .spike_selected(d_spike_selected), .spike_uses(d_spikes),
   .held_rotation(d_rotation), .cursor_over_ui(d_ui),
   .grid_data(d_grid), .wall_map(d_wall),
   .ripple_active(d_ripple_active), .ripple_radius(d_ripple_radius),
   .ripple_x(d_ripple_x), .ripple_y(d_ripple_y), .ripple_block(d_ripple_block),
   .oled_colour(board_colour), .cursor_pixel(cursor_pixel), .cursor_colour(cursor_colour));

 combat_renderer #(
   .BASE_CELL(BASE_CELL),
   .ENEMIES(ENEMIES),
   .TURRETS(TURRETS) 
 ) actors 
  (.X(X), .Y(Y), .turret_cells(d_turret_cells), .turret_active(d_turret_active),
   .turret_animation(d_turret_animation), .turret_direction_bus(d_turret_direction_bus),
   .enemy_x_bus(d_enemy_x), .enemy_y_bus(d_enemy_y),
   .enemy_active(d_enemy_active), .enemy_blinking(d_enemy_blinking),
   .enemy_class_bus(d_enemy_class),
   .projectile_x_bus(d_projectile_x), .projectile_y_bus(d_projectile_y),
   .projectile_active(d_projectile_active), .base_health(d_base_health),
   .base_destroyed(d_base_destroyed), .base_dmg_animation(d_base_dmg), .freeze_active(d_freeze_active),
   .combat_pixel(combat_pixel), .combat_colour(combat_colour));

 wire bomb_pixel;
 wire [15:0] bomb_colour;
 bomb_effect_renderer explosion
  (.X(X), .Y(Y), .active(d_bomb_active), .radius(d_bomb_radius),
   .effect_pixel(bomb_pixel), .effect_colour(bomb_colour));

 defeat_screen defeated(.pixel_x(X), .pixel_y(Y), .pixel_data(defeat_colour));

 assign oled_colour = d_base_destroyed ? defeat_colour :
                      cursor_pixel ? cursor_colour :
                      ui_pixel ? ui_colour :
                      bomb_pixel ? bomb_colour :
                      combat_pixel ? combat_colour :
                      board_colour;
 assign restart_game = ui_restart || (base_destroyed && (left_press || cancel_press));

 reg [31:0] invalid_count;
 always @(posedge basys_clock) begin
  if(game_reset) invalid_count <= 0;
  else if(invalid_pulse) invalid_count <= CLOCK_HZ / 3;
  else if(invalid_count != 0) invalid_count <= invalid_count - 1'b1;
 end
 assign LED = {base_destroyed, (invalid_count != 0), route_busy, build_busy, countdown_led};
endmodule