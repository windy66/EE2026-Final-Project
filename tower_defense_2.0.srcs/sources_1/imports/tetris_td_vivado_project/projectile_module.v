`timescale 1ns / 1ps
 
module projectile_module #(
    parameter integer ENEMIES = 8,
    parameter integer TARGET_BITS =
        (ENEMIES <= 1) ? 1 : $clog2(ENEMIES),
    parameter integer PROJECTILE_SPEED = 2
)(
    input clk,
    input reset,
    input tick,
    input enable,
    input fire,

    input [6:0] turret_x,
    input [5:0] turret_y,
    input [3:0] damage_amount,

    input [TARGET_BITS-1:0] selected_target,

    input [ENEMIES*7-1:0] enemy_x_bus,
    input [ENEMIES*6-1:0] enemy_y_bus,
    input [ENEMIES-1:0] enemy_active,
    input [ENEMIES*8-1:0] enemy_generation_bus,

    output reg active,
    output reg [6:0] projectile_x,
    output reg [5:0] projectile_y,
    output reg hit_event,
    output reg [TARGET_BITS-1:0] hit_target,
    output reg [3:0] hit_damage
);

    reg [TARGET_BITS-1:0] target_index;
    reg [7:0] target_generation;
    reg [3:0] stored_damage;

    reg [7:0] tx;          // Enemy X coordinate + 4
    reg [6:0] ty;          // Enemy Y coordinate + 4
    reg signed [8:0] dx;   // Signed horizontal difference
    reg signed [8:0] dy;   // Signed vertical difference

    /*
     * Read the current position of the selected enemy.
     * The +4 aims at the centre of the enemy sprite.
     */
    always @(*) begin
        tx = 8'd0;
        ty = 7'd0;
        dx = 9'sd0;
        dy = 9'sd0;
        
        if (target_index < ENEMIES) begin
            tx = {1'b0, enemy_x_bus[target_index*7 +: 7]} + 8'd4;
            ty = {1'b0, enemy_y_bus[target_index*6 +: 6]} + 7'd4;
    
            // Explicit zero-extension prevents signed-width problems
            dx = $signed({2'b00, projectile_x}) -
                 $signed({1'b0, tx});
    
            dy = $signed({3'b000, projectile_y}) -
                 $signed({2'b00, ty});
    
            if (dx < 0)
                dx = -dx;
    
            if (dy < 0)
                dy = -dy;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            active <= 1'b0;
            projectile_x <= 0;
            projectile_y <= 0;
            target_index <= 0;
            target_generation <= 0;
            stored_damage <= 0;
            hit_event <= 1'b0;
            hit_target <= 0;
            hit_damage <= 0;
        end
        else begin
            hit_event <= 1'b0;
            hit_damage <= 0;

            if (!enable) begin
                active <= 1'b0;
            end

            /*
             * Start a projectile only if the selected target index is valid
             * and the target is currently active.
             */
            else if (fire &&
                     !active &&
                     selected_target < ENEMIES &&
                     enemy_active[selected_target]) begin

                active <= 1'b1;

                projectile_x <= turret_x + 7'd4;
                projectile_y <= turret_y + 6'd4;

                target_index <= selected_target;

                target_generation <=
                    enemy_generation_bus[selected_target*8 +: 8];

                stored_damage <= damage_amount;
            end

            else if (active) begin

                /*
                 * Destroy the projectile if the enemy died or its slot
                 * was reused for a different enemy.
                 */
                if (target_index >= ENEMIES ||
                    !enemy_active[target_index] ||
                    target_generation !=
                    enemy_generation_bus[target_index*8 +: 8]) begin

                    active <= 1'b0;
                end

                else if (tick) begin

                    /*
                     * Hit when both axes are within projectile movement
                     * distance of the enemy.
                     */
                    if (dx <= PROJECTILE_SPEED &&
                        dy <= PROJECTILE_SPEED) begin

                        active <= 1'b0;
                        hit_event <= 1'b1;
                        hit_target <= target_index;
                        hit_damage <= stored_damage;
                    end

                    else begin
                        /*
                         * Move horizontally without overshooting.
                         */
                        if (dx <= PROJECTILE_SPEED)
                            projectile_x <= tx;
                        else if (projectile_x < tx)
                            projectile_x <=
                                projectile_x + PROJECTILE_SPEED;
                        else
                            projectile_x <=
                                projectile_x - PROJECTILE_SPEED;

                        /*
                         * Move vertically without overshooting.
                         */
                        if (dy <= PROJECTILE_SPEED)
                            projectile_y <= ty;
                        else if (projectile_y < ty)
                            projectile_y <=
                                projectile_y + PROJECTILE_SPEED;
                        else
                            projectile_y <=
                                projectile_y - PROJECTILE_SPEED;
                    end
                end
            end
        end
    end

endmodule