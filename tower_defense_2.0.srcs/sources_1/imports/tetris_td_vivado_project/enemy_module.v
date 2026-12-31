`timescale 1ns / 1ps

module enemy_module #(parameter MOVE_TICKS=4, parameter BASE_CELL=49)(
    input clk, reset, tick, enable, spawn,
    input freeze_active,
    input [1:0] enemy_class,
    input [5:0] damage,
    input path_ready,
    input [615:0] next_cell_bus,
    output reg [6:0] enemy_x,
    output reg [5:0] enemy_y,
    output reg [6:0] enemy_cell,
    output reg entered_tile,
    output reg [3:0] health,
    output reg active,
    output blinking,
    output reg [7:0] generation,
    output reg kill_event,
    output reg base_attack_event,
    output reg [3:0] base_attack_damage,
    output reg [1:0] saved_class
);
    //reg [1:0] saved_class;
    reg [7:0] move_count, blink_count;
    reg [6:0] target_cell, target_x;
    reg [5:0] target_y;
    reg moving;
    wire [6:0] next_cell = enemy_cell < 88 ?
        next_cell_bus[enemy_cell*7 +: 7] : 7'd127;
    assign blinking = active && blink_count != 0;

    always @(posedge clk) begin
        if (reset) begin
            enemy_x<=7'd8; enemy_y<=0; enemy_cell<=0;
            target_x<=7'd8; target_y<=0; target_cell<=0;
            entered_tile<=0;
            health<=0; active<=0; generation<=0;
            saved_class<=0; moving<=0; move_count<=0; blink_count<=0;
            kill_event<=0; base_attack_event<=0; base_attack_damage<=0;
        end else begin
            kill_event<=0;
            base_attack_event<=0;
            base_attack_damage<=0;
            entered_tile<=0;
            if (!enable) begin
                active<=0; moving<=0; blink_count<=0;
            end else if (spawn && !active) begin
                enemy_x<=7'd8; enemy_y<=0; enemy_cell<=0;
                target_x<=7'd8; target_y<=0; target_cell<=0;
                saved_class<=enemy_class;
                //health<= enemy_class == 0 ? 4'd12 : 4'd6;
                case (enemy_class)
                    2'd0: health <= 4'd4; // Basic enemy
                    2'd1: health <= 4'd8;  
                    2'd2: health <= 4'd10; 
                    2'd3: health <= 4'd15; 
                    default: health <= 4'd4;
                endcase
                active<=1; moving<=0; move_count<=0; blink_count<=0;
                generation<=generation+1'b1;
            end else if (active) begin
                if (damage!=0) begin
                    if (damage>=health) begin
                        health<=0; active<=0; moving<=0; kill_event<=1;
                    end else begin
                        health<=health-damage;
                        blink_count<=8'd8;
                    end
                end
                if (tick && !(damage!=0 && damage>=health)) begin
                    if (blink_count!=0 && damage==0) blink_count<=blink_count-1'b1;
                    if (enemy_cell==BASE_CELL && !moving) begin
                        active<=0;
                        base_attack_event<=1;
                        case (saved_class)
                            2'd0: base_attack_damage <= 4'd1;
                            2'd1: base_attack_damage <= 4'd2;
                            2'd2: base_attack_damage <= 4'd3;
                            2'd3: base_attack_damage <= 4'd4;
                            default: base_attack_damage <= 4'd1;
                        endcase
                    end else if (!freeze_active) begin
                        if (move_count!=0) begin
                            move_count<=move_count-1'b1;
                        end else begin
                            move_count<=MOVE_TICKS-1;
                            if (!moving && path_ready && next_cell<88 && next_cell!=enemy_cell) begin
                                target_cell<=next_cell;
                                target_x<=7'd8+(next_cell%11)*8;
                                target_y<=(next_cell/11)*8;
                                moving<=1;
                            end else if (moving) begin
                                if (enemy_x<target_x) enemy_x<=enemy_x+1'b1;
                                else if (enemy_x>target_x) enemy_x<=enemy_x-1'b1;
                                else if (enemy_y<target_y) enemy_y<=enemy_y+1'b1;
                                else if (enemy_y>target_y) enemy_y<=enemy_y-1'b1;
                                else begin
                                    enemy_cell<=target_cell;
                                    entered_tile<=1;
                                    moving<=0;
                                end
                            end
                        end
                    end
                end
            end
        end
    end
endmodule