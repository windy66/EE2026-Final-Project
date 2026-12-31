`timescale 1ns / 1ps

module td_combat #(
    parameter BASE_CELL=49,
    parameter integer ENEMIES = 8,
    parameter integer TURRETS = 4,
    parameter MOVE_TICKS=4,
    parameter SPAWN_INTERVAL_TICKS=60,
    parameter TURRET_COOLDOWN_TICKS=15,
    parameter TURRET_RANGE=24,
    parameter PROJECTILE_SPEED=2,
    parameter integer TARGET_BITS = (ENEMIES <= 1) ? 1 : $clog2(ENEMIES),
    parameter integer KILL_BITS = (ENEMIES <= 1) ? 1 : $clog2(ENEMIES + 1)
)(
    input clk, reset, tick, wave_start, wave_active,
    input [6:0] level,
    input path_ready,
    
    input [615:0] next_cell_bus,
    
    input  [TURRETS*7-1:0] turret_cells,
    input  [TURRETS-1:0] turret_active,
    input  [ENEMIES-1:0] enemy_spike_damage,
    input double_shot_active,
    input shield_pulse,
    input freeze_pulse,
    output freeze_active,
    input bomb_pulse,
    input repair_pulse,
    
    output [ENEMIES*7-1:0] enemy_x_bus,
    output [ENEMIES*6-1:0] enemy_y_bus,
    output [ENEMIES*2-1:0] enemy_class_bus,
    output [ENEMIES*7-1:0] enemy_cell_bus,
    output [ENEMIES-1:0] enemy_entered_Mask,
    output [ENEMIES-1:0] enemy_active,
    output [ENEMIES-1:0] enemy_blinking,

    
    output [TURRETS-1:0] turret_animation,
    output [TURRETS*2-1:0] turret_direction_bus,
    
    output [TURRETS*7-1:0] projectile_x_bus,
    output [TURRETS*6-1:0] projectile_y_bus,
    output [TURRETS-1:0] projectile_active,
    
    output [3:0] base_health,
    output base_destroyed,
    output base_dmg_animation,
    output reg wave_done,
    output reg [KILL_BITS-1:0] kill_count
);
    reg wave_running;
    reg [8:0] quota, spawned;
    reg [15:0] random_state;
    reg [9:0] freeze_ticks;
    assign freeze_active = freeze_ticks != 0;
    wire running = wave_running && wave_active && !base_destroyed;
    wire round_reset = reset || wave_start;
    wire [1:0] next_class;
    wire spawn_ready;
    
    reg [ENEMIES-1:0] spawn_slots;
    reg slot_found;

    
    wire [ENEMIES*8-1:0] generation_bus;
    wire [ENEMIES-1:0] enemy_kill_events;
    wire [ENEMIES-1:0] enemy_attack_events;
    wire [ENEMIES*4-1:0] enemy_attack_damage;
    
    wire [TURRETS-1:0] shot_hit_events;
    wire [TURRETS*TARGET_BITS-1:0] shot_hit_targets;
    wire [TURRETS*4-1:0] shot_hit_damage;
    
    reg [5:0] enemy_damage [0:ENEMIES-1];
    wire [ENEMIES*6-1:0] enemy_damage_bus;
    
    reg [6:0] base_damage;
    integer e, s, slot;
    
    // enemy's health tracker: tracks whether damaged
    genvar db;
    generate
        for (db = 0; db < ENEMIES; db = db + 1) begin : damage_bus_export
            assign enemy_damage_bus[db*6 +: 6] =
                enemy_damage[db];
        end
    endgenerate
    
    // SPAWN LOGIC
    wire spawn_request;

    assign spawn_request =
        running &&
        path_ready &&
        !freeze_active &&
        spawned < quota &&
        spawn_ready &&
        !(&enemy_active);
    
    // RANDOMISE ENEMY CLASS
    enemy_class_randomizer choose_class(.RANDOM_VALUE(random_state),
        .LEVEL(level), 
        .ENEMY_CLASS(next_class));
    enemy_spawn_interval #(
        .INTERVAL_TICKS(SPAWN_INTERVAL_TICKS)
    ) spawn_timer (
        .clk(clk),
        .reset(round_reset),
        .tick(tick),
        .enable(
            running &&
            path_ready &&
            !freeze_active &&
            spawned < quota &&
            !(&enemy_active)
        ),
        .accept(spawn_request),
        .ready(spawn_ready)
    );
    
    
    // Enemies dealing damage to base
    always @(*) begin
        base_damage = 0;
        kill_count = 0;
    
        for (e = 0; e < ENEMIES; e = e + 1) begin
            enemy_damage[e] =
                (enemy_spike_damage[e] ? 6'd1 : 6'd0) +
                (bomb_pulse ? 6'd12 : 6'd0);
    
            if (enemy_attack_events[e])
                base_damage =
                    base_damage + enemy_attack_damage[e*4 +: 4];
    
            if (enemy_kill_events[e])
                kill_count = kill_count + 1'b1;
    
            for (s = 0; s < TURRETS; s = s + 1) begin
                if (shot_hit_events[s] &&
                    shot_hit_targets[s*TARGET_BITS +: TARGET_BITS] == e) begin
    
                    enemy_damage[e] =
                        enemy_damage[e] +
                        shot_hit_damage[s*4 +: 4];
                end
            end
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            wave_running <= 0; quota <= 0; spawned <= 0;
            wave_done <= 0; random_state <= 16'h1ace;
            freeze_ticks <= 0;
        end else begin
            wave_done <= 0;
            if (wave_start) begin
                wave_running <= 1;
                quota <= {2'b00, level} + 9'd4;
                spawned <= 0;
                freeze_ticks <= 0;
                random_state <= 16'h1ace ^ {9'd0, level};
            end else if (!wave_active || base_destroyed) begin
                wave_running <= 0;
                freeze_ticks <= 0;
            end else if (running) begin
                if (freeze_pulse)
                    freeze_ticks <= 10'd300; // 5 seconds at 60 Hz
                else if (tick && freeze_ticks != 0)
                    freeze_ticks <= freeze_ticks - 1'b1;

                if (tick)
                    random_state <= {random_state[14:0], random_state[15]^random_state[13]^random_state[12]^random_state[10]};
                if (spawn_request) spawned <= spawned + 1'b1;
                if (spawned >= quota && enemy_active == 0 && enemy_attack_events == 0) begin
                    wave_done <= 1;
                    wave_running <= 0;
                end
            end
        end
    end

    base_module base(
        .clk(clk), .reset(reset), .tick(tick),
        .repair_pulse(repair_pulse), .shield_pulse(shield_pulse),
        .damage(base_damage), .base_health(base_health),
        .base_destroyed(base_destroyed), .blinking(base_dmg_animation)
    );
    
    /*
    genvar g;
    generate for (g = 0; g < 4; g = g + 1) begin: slots
        wire [6:0] turret_cell = turret_cells[g*7 +: 7];
        wire [6:0] turret_x = 7'd8 + (turret_cell % 11) * 8;
        wire [5:0] turret_y = (turret_cell / 11) * 8;
        wire turret_enabled = running && turret_active[g] && turret_cell < 88;
        wire fire;
        wire [1:0] selected_target;
        wire [3:0] turret_damage;
        wire [3:0] boosted_damage = double_shot_active ? 4'd4 : turret_damage;

        enemy_module #(.MOVE_TICKS(MOVE_TICKS), .BASE_CELL(BASE_CELL)) enemy
            (.clk(clk), .reset(round_reset), .tick(tick), .enable(running),
             .spawn(spawn_slots[g]), .freeze_active(freeze_active),
             .enemy_class(next_class), .damage(enemy_damage[g]),
             .path_ready(path_ready), .next_cell_bus(next_cell_bus),
             .enemy_x(enemy_x_bus[g*7 +: 7]), .enemy_y(enemy_y_bus[g*6 +: 6]),
             .enemy_cell(enemy_cell_bus[g*7 +: 7]), .entered_tile(enemy_entered_Mask[g]),
             .health(), .active(enemy_active[g]), .blinking(enemy_blinking[g]),
             .generation(generation_bus[g*8 +: 8]), .kill_event(enemy_kill_events[g]),
             .base_attack_event(enemy_attack_events[g]), .base_attack_damage(enemy_attack_damage[g*4 +: 4]),
             .saved_class(enemy_class_bus[g*2 +: 2]));

        turret_module #(.RANGE(TURRET_RANGE), .COOLDOWN_TICKS(TURRET_COOLDOWN_TICKS)) turret
            (.clk(clk), .reset(round_reset), .tick(tick), .enable(turret_enabled),
             .projectile_busy(projectile_active[g]), .turret_x(turret_x), .turret_y(turret_y),
             .enemy_x_bus(enemy_x_bus), .enemy_y_bus(enemy_y_bus), .enemy_active(enemy_active),
             .fire(fire), .target_index(selected_target), .damage_amount(turret_damage),
             .fire_animation(turret_animation[g]));

        projectile_module #(.PROJECTILE_SPEED(PROJECTILE_SPEED)) shot
            (.clk(clk), .reset(round_reset), .tick(tick), .enable(turret_enabled), .fire(fire),
             .turret_x(turret_x), .turret_y(turret_y), .damage_amount(boosted_damage),
             .selected_target(selected_target), .enemy_x_bus(enemy_x_bus), .enemy_y_bus(enemy_y_bus),
             .enemy_active(enemy_active), .enemy_generation_bus(generation_bus),
             .active(projectile_active[g]), .projectile_x(projectile_x_bus[g*7 +: 7]),
             .projectile_y(projectile_y_bus[g*6 +: 6]), .hit_event(shot_hit_events[g]),
             .hit_target(shot_hit_targets[g*2 +: 2]), .hit_damage(shot_hit_damage[g*4 +: 4]));
    end endgenerate
    */
    
    // ENEMIES
    enemy_manager #(
        .MAX_ENEMIES(ENEMIES),
        .BASE_CELL(BASE_CELL),
        .MOVE_TICKS(MOVE_TICKS),
        .CELL_COUNT(88)
    ) enemies (
        .clk(clk),
        .reset(round_reset),
        .tick(tick),
        .enable(running),
    
        .spawn_request(spawn_request),
        .spawn_class(next_class),
    
        .freeze_active(freeze_active),
        .path_ready(path_ready),
        .next_cell_bus(next_cell_bus),
        .damage_bus(enemy_damage_bus),
    
        .enemy_x_bus(enemy_x_bus),
        .enemy_y_bus(enemy_y_bus),
        .enemy_cell_bus(enemy_cell_bus),
        .enemy_class_bus(enemy_class_bus),
        .enemy_active(enemy_active),
        .blinking(enemy_blinking),
    
        .entered_tile(enemy_entered_Mask),
        .kill_event(enemy_kill_events),
        .base_attack_event(enemy_attack_events),
        .base_attack_damage(enemy_attack_damage),
        .generation_bus(generation_bus)
    );
    
    
    // TURRETS
    genvar tg;
    generate
        for (tg = 0; tg < TURRETS; tg = tg + 1) begin : turret_slots
    
            wire [6:0] turret_cell =
                turret_cells[tg*7 +: 7];
    
            wire [6:0] turret_x =
                7'd8 + (turret_cell % 11) * 8;
    
            wire [5:0] turret_y =
                (turret_cell / 11) * 8;
    
            wire turret_enabled =
                running &&
                turret_active[tg] &&
                turret_cell < 88;
    
            wire fire;
            wire [TARGET_BITS-1:0] selected_target;
            wire [3:0] turret_damage;
    
            wire [3:0] boosted_damage =
                double_shot_active ? 4'd4 : turret_damage;
    
            turret_module #(
                .ENEMIES(ENEMIES),
                .TARGET_BITS(TARGET_BITS),
                .RANGE(TURRET_RANGE),
                .COOLDOWN_TICKS(TURRET_COOLDOWN_TICKS)
            ) turret (
                .clk(clk),
                .reset(round_reset),
                .tick(tick),
                .enable(turret_enabled),
                .projectile_busy(projectile_active[tg]),
                .turret_x(turret_x),
                .turret_y(turret_y),
                .enemy_x_bus(enemy_x_bus),
                .enemy_y_bus(enemy_y_bus),
                .enemy_active(enemy_active),
                .fire(fire),
                .target_index(selected_target),
                .damage_amount(turret_damage),
                .fire_animation(turret_animation[tg]),
                .aim_direction(turret_direction_bus[tg*2 +: 2])
            );
    
            projectile_module #(
                .ENEMIES(ENEMIES),
                .TARGET_BITS(TARGET_BITS),
                .PROJECTILE_SPEED(PROJECTILE_SPEED)
            ) shot (
                .clk(clk),
                .reset(round_reset),
                .tick(tick),
                .enable(turret_enabled),
                .fire(fire),
                .turret_x(turret_x),
                .turret_y(turret_y),
                .damage_amount(boosted_damage),
                .selected_target(selected_target),
                .enemy_x_bus(enemy_x_bus),
                .enemy_y_bus(enemy_y_bus),
                .enemy_active(enemy_active),
                .enemy_generation_bus(generation_bus),
                .active(projectile_active[tg]),
                .projectile_x(projectile_x_bus[tg*7 +: 7]),
                .projectile_y(projectile_y_bus[tg*6 +: 6]),
                .hit_event(shot_hit_events[tg]),
                .hit_target(
                    shot_hit_targets[tg*TARGET_BITS +: TARGET_BITS]
                ),
                .hit_damage(shot_hit_damage[tg*4 +: 4])
            );
    
        end
    endgenerate
    
    
endmodule