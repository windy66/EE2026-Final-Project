`timescale 1ns / 1ps

module turret_module #(
    parameter integer ENEMIES = 8,
    parameter integer TARGET_BITS =
        (ENEMIES <= 1) ? 1 : $clog2(ENEMIES),
    parameter integer RANGE = 24,
    parameter integer COOLDOWN_TICKS = 15
)(
    input clk,
    input reset,
    input tick,
    input enable,
    input projectile_busy,

    input [6:0] turret_x,
    input [5:0] turret_y,

    input [ENEMIES*7-1:0] enemy_x_bus,
    input [ENEMIES*6-1:0] enemy_y_bus,
    input [ENEMIES-1:0] enemy_active,

    output reg fire,
    output reg [TARGET_BITS-1:0] target_index,
    output [3:0] damage_amount,
    output fire_animation,
    output reg [1:0] aim_direction
);

    localparam integer COOLDOWN_BITS =
        (COOLDOWN_TICKS <= 1) ? 1 : $clog2(COOLDOWN_TICKS + 1);
    // direction
    
    localparam [1:0] DIR_UP_R   = 2'd0;
    localparam [1:0] DIR_DOWN_R = 2'd1;
    localparam [1:0] DIR_DOWN_L = 2'd2;
    localparam [1:0] DIR_UP_L   = 2'd3;
    
    reg [1:0] candidate_direction;
    reg signed [8:0] target_dx, target_dy;

    reg [COOLDOWN_BITS-1:0] cooldown;
    reg [3:0] animation_count;

    reg target_found;
    reg [TARGET_BITS-1:0] candidate;

    integer i;
    integer ex, ey;
    reg signed [8:0] dx, dy;

    assign damage_amount = 4'd1;

    assign fire_animation =
        enable && animation_count != 0;

    /*
     * Select the first active enemy within Manhattan distance.
     */
    always @(*) begin
        target_found = 1'b0;
        candidate = {TARGET_BITS{1'b0}};
        candidate_direction = DIR_UP_L;

        target_dx = 0;
        target_dy = 0;
        
        ex = 0;
        ey = 0;
        dx = 0;
        dy = 0;

        for (i = 0; i < ENEMIES; i = i + 1) begin
            ex = enemy_x_bus[i*7 +: 7] + 4;
            ey = enemy_y_bus[i*6 +: 6] + 4;

            dx = ex - (turret_x + 4);
            dy = ey - (turret_y + 4);

            if (dx < 0)
                dx = -dx;

            if (dy < 0)
                dy = -dy;

            if (!target_found &&
                enemy_active[i] &&
                ((dx + dy) <= RANGE)) begin

                target_found = 1'b1;
                candidate = i;
                
                // Signed direction toward the selected enemy
                target_dx = ex - (turret_x + 4);
                target_dy = ey - (turret_y + 4);
    
                // Select one of four diagonal directions
                if (target_dx >= 0 && target_dy >= 0) begin
                    candidate_direction = DIR_DOWN_R;
                end
                else if (target_dx >= 0 && target_dy < 0) begin
                    candidate_direction = DIR_UP_R;
                end
                else if (target_dx < 0 && target_dy >= 0) begin
                    candidate_direction = DIR_DOWN_L;
                end
                else begin
                    candidate_direction = DIR_UP_L;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            fire <= 1'b0;
            target_index <= {TARGET_BITS{1'b0}};
            cooldown <= 0;
            animation_count <= 0;
            aim_direction <= DIR_UP_L;
        end
        else begin
            fire <= 1'b0;

            if (!enable) begin
                cooldown <= 0;
                animation_count <= 0;
            end
            else if (tick) begin

                if (cooldown != 0)
                    cooldown <= cooldown - 1'b1;

                if (animation_count != 0)
                    animation_count <= animation_count - 1'b1;

                if (target_found &&
                    cooldown == 0 &&
                    !projectile_busy) begin

                    fire <= 1'b1;
                    target_index <= candidate;
                    
                    // Store the firing direction for the renderer
                    aim_direction <= candidate_direction;

                    if (COOLDOWN_TICKS > 0)
                        cooldown <= COOLDOWN_TICKS - 1;
                    else
                        cooldown <= 0;

                    animation_count <= 4'd10;
                end
            end
        end
    end

endmodule