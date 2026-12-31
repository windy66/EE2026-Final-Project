`timescale 1ns / 1ps

module enemy_manager #(
    parameter integer MAX_ENEMIES = 12,
    parameter integer BASE_CELL   = 49,
    parameter integer MOVE_TICKS  = 4,
    parameter integer CELL_COUNT  = 88,
    parameter integer ENEMY_BITS  =
        (MAX_ENEMIES <= 1) ? 1 : $clog2(MAX_ENEMIES)
)(
    input clk,
    input reset,
    input tick,
    input enable,

    input spawn_request,
    input [1:0] spawn_class,

    input freeze_active,
    input path_ready,
    input [615:0] next_cell_bus,

    input [MAX_ENEMIES*6-1:0] damage_bus,

    output [MAX_ENEMIES*7-1:0] enemy_x_bus,
    output [MAX_ENEMIES*6-1:0] enemy_y_bus,
    output [MAX_ENEMIES*7-1:0] enemy_cell_bus,
    output [MAX_ENEMIES*2-1:0] enemy_class_bus,
    output [MAX_ENEMIES-1:0] enemy_active,
    output [MAX_ENEMIES-1:0] blinking,

    output reg [MAX_ENEMIES-1:0] entered_tile,
    output reg [MAX_ENEMIES-1:0] kill_event,
    output reg [MAX_ENEMIES-1:0] base_attack_event,
    output reg [MAX_ENEMIES*4-1:0] base_attack_damage,
    output reg [MAX_ENEMIES*8-1:0] generation_bus
);

    reg [6:0] enemy_x [0:MAX_ENEMIES-1];
    reg [5:0] enemy_y [0:MAX_ENEMIES-1];
    reg [6:0] enemy_cell [0:MAX_ENEMIES-1];

    reg [6:0] target_x [0:MAX_ENEMIES-1];
    reg [5:0] target_y [0:MAX_ENEMIES-1];
    reg [6:0] target_cell [0:MAX_ENEMIES-1];

    reg [1:0] enemy_class [0:MAX_ENEMIES-1];
    reg [3:0] enemy_health [0:MAX_ENEMIES-1];

    reg [7:0] move_count [0:MAX_ENEMIES-1];
    reg [7:0] blink_count [0:MAX_ENEMIES-1];
    reg [5:0] pending_damage [0:MAX_ENEMIES-1];

    reg active [0:MAX_ENEMIES-1];
    reg moving [0:MAX_ENEMIES-1];

    reg [ENEMY_BITS-1:0] service_index;
    reg service_active;

    reg [ENEMY_BITS-1:0] spawn_index;
    reg spawn_found;

    wire [6:0] current_next_cell =
        enemy_cell[service_index] < CELL_COUNT ?
        next_cell_bus[enemy_cell[service_index]*7 +: 7] :
        7'd127;

    wire [6:0] damage_sum =
        pending_damage[service_index] +
        damage_bus[service_index*6 +: 6];

    wire [5:0] service_damage =
        damage_sum > 7'd63 ? 6'd63 : damage_sum[5:0];

    integer i;

    genvar g;
    generate
        for (g = 0; g < MAX_ENEMIES; g = g + 1) begin : export_state

            assign enemy_x_bus[g*7 +: 7] =
                enemy_x[g];

            assign enemy_y_bus[g*6 +: 6] =
                enemy_y[g];

            assign enemy_cell_bus[g*7 +: 7] =
                enemy_cell[g];

            assign enemy_class_bus[g*2 +: 2] =
                enemy_class[g];

            assign enemy_active[g] =
                active[g];

            assign blinking[g] =
                active[g] && (blink_count[g] != 0);

        end
    endgenerate

    always @(*) begin
        spawn_found = 1'b0;
        spawn_index = 0;

        for (i = 0; i < MAX_ENEMIES; i = i + 1) begin
            if (!spawn_found && !active[i]) begin
                spawn_found = 1'b1;
                spawn_index = i;
            end
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            service_index <= 0;
            service_active <= 1'b0;

            entered_tile <= 0;
            kill_event <= 0;
            base_attack_event <= 0;
            base_attack_damage <= 0;
            generation_bus <= 0;

            for (i = 0; i < MAX_ENEMIES; i = i + 1) begin
                enemy_x[i] <= 7'd8;
                enemy_y[i] <= 6'd0;
                enemy_cell[i] <= 7'd0;

                target_x[i] <= 7'd8;
                target_y[i] <= 6'd0;
                target_cell[i] <= 7'd0;

                enemy_class[i] <= 2'd0;
                enemy_health[i] <= 4'd0;

                move_count[i] <= 8'd0;
                blink_count[i] <= 8'd0;
                pending_damage[i] <= 6'd0;

                active[i] <= 1'b0;
                moving[i] <= 1'b0;
            end
        end
        else begin
            entered_tile <= 0;
            kill_event <= 0;
            base_attack_event <= 0;
            base_attack_damage <= 0;

            /*
             * Store damage until its enemy slot is serviced.
             */
            for (i = 0; i < MAX_ENEMIES; i = i + 1) begin
                if (service_active && i == service_index) begin
                    /*
                     * The current damage bus is included directly
                     * through service_damage.
                     */
                    pending_damage[i] <= 6'd0;
                end
                else if (damage_bus[i*6 +: 6] != 0) begin
                    if ((pending_damage[i] +
                         damage_bus[i*6 +: 6]) > 6'd63) begin
                        pending_damage[i] <= 6'd63;
                    end
                    else begin
                        pending_damage[i] <=
                            pending_damage[i] +
                            damage_bus[i*6 +: 6];
                    end
                end
            end

            /*
             * Spawn one enemy into the first free slot.
             */
            if (spawn_request && spawn_found) begin
                enemy_x[spawn_index] <= 7'd8;
                enemy_y[spawn_index] <= 6'd0;
                enemy_cell[spawn_index] <= 7'd0;

                target_x[spawn_index] <= 7'd8;
                target_y[spawn_index] <= 6'd0;
                target_cell[spawn_index] <= 7'd0;

                enemy_class[spawn_index] <= spawn_class;
                move_count[spawn_index] <= 8'd0;
                blink_count[spawn_index] <= 8'd0;
                pending_damage[spawn_index] <= 6'd0;

                moving[spawn_index] <= 1'b0;
                active[spawn_index] <= 1'b1;

                case (spawn_class)
                    2'd0: enemy_health[spawn_index] <= 4'd4;
                    2'd1: enemy_health[spawn_index] <= 4'd8;
                    2'd2: enemy_health[spawn_index] <= 4'd11;
                    2'd3: enemy_health[spawn_index] <= 4'd15;
                endcase

                generation_bus[spawn_index*8 +: 8] <=
                    generation_bus[spawn_index*8 +: 8] + 1'b1;
            end

            /*
             * Stop scheduling when disabled.
             */
            if (!enable) begin
                service_index <= 0;
                service_active <= 1'b0;
            end

            /*
             * Start servicing all enemies once per game tick.
             */
            else if (!service_active && tick) begin
                service_index <= 0;
                service_active <= 1'b1;
            end

            /*
             * Service one enemy per raw clock.
             */
            else if (service_active) begin

                /*
                 * Damage takes priority over movement.
                 */
                if (active[service_index] &&
                    service_damage != 0) begin

                    if (service_damage >=
                        enemy_health[service_index]) begin

                        enemy_health[service_index] <= 4'd0;
                        active[service_index] <= 1'b0;
                        moving[service_index] <= 1'b0;
                        blink_count[service_index] <= 8'd0;
                        kill_event[service_index] <= 1'b1;
                    end
                    else begin
                        enemy_health[service_index] <=
                            enemy_health[service_index] -
                            service_damage;

                        blink_count[service_index] <= 8'd8;
                    end
                end

                /*
                 * Blink countdown when no new damage arrives.
                 */
                else if (active[service_index] &&
                         blink_count[service_index] != 0) begin

                    blink_count[service_index] <=
                        blink_count[service_index] - 1'b1;
                end

                /*
                 * Movement and base attack.
                 */
                if (active[service_index] &&
                    service_damage == 0 &&
                    !freeze_active) begin

                    /*
                     * Enemy has reached the base.
                     */
                    if (enemy_cell[service_index] == BASE_CELL &&
                        !moving[service_index]) begin

                        active[service_index] <= 1'b0;
                        moving[service_index] <= 1'b0;
                        base_attack_event[service_index] <= 1'b1;

                        case (enemy_class[service_index])
                            2'd0:
                                base_attack_damage[
                                    service_index*4 +: 4] <= 4'd1;

                            2'd1:
                                base_attack_damage[
                                    service_index*4 +: 4] <= 4'd2;

                            2'd2:
                                base_attack_damage[
                                    service_index*4 +: 4] <= 4'd3;

                            2'd3:
                                base_attack_damage[
                                    service_index*4 +: 4] <= 4'd4;
                        endcase
                    end

                    /*
                     * Wait before the next movement update.
                     */
                    else if (move_count[service_index] != 0) begin
                        move_count[service_index] <=
                            move_count[service_index] - 1'b1;
                    end

                    else begin
                        move_count[service_index] <=
                            MOVE_TICKS - 1;

                        /*
                         * Begin movement toward the next path cell.
                         */
                        if (!moving[service_index] &&
                            path_ready &&
                            current_next_cell < CELL_COUNT &&
                            current_next_cell !=
                            enemy_cell[service_index]) begin

                            target_cell[service_index] <=
                                current_next_cell;

                            target_x[service_index] <=
                                7'd8 +
                                (current_next_cell % 11) * 8;

                            target_y[service_index] <=
                                (current_next_cell / 11) * 8;

                            moving[service_index] <= 1'b1;
                        end

                        /*
                         * Move exactly one pixel toward the target.
                         */
                        else if (moving[service_index]) begin

                            if (enemy_x[service_index] <
                                target_x[service_index]) begin

                                enemy_x[service_index] <=
                                    enemy_x[service_index] + 1'b1;
                            end

                            else if (enemy_x[service_index] >
                                     target_x[service_index]) begin

                                enemy_x[service_index] <=
                                    enemy_x[service_index] - 1'b1;
                            end

                            else if (enemy_y[service_index] <
                                     target_y[service_index]) begin

                                enemy_y[service_index] <=
                                    enemy_y[service_index] + 1'b1;
                            end

                            else if (enemy_y[service_index] >
                                     target_y[service_index]) begin

                                enemy_y[service_index] <=
                                    enemy_y[service_index] - 1'b1;
                            end

                            else begin
                                enemy_cell[service_index] <=
                                    target_cell[service_index];

                                entered_tile[service_index] <= 1'b1;
                                moving[service_index] <= 1'b0;
                            end
                        end
                    end
                end

                /*
                 * Advance to the next enemy.
                 */
                if (service_index == MAX_ENEMIES-1) begin
                    service_index <= 0;
                    service_active <= 1'b0;
                end
                else begin
                    service_index <= service_index + 1'b1;
                end
            end
        end
    end

endmodule