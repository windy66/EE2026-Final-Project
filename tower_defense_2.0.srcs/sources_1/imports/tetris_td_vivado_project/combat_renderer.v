`timescale 1ns / 1ps
// Adapted from set 1 game_renderer, renamed to avoid the shop renderer.
// combat_pixel explicitly identifies opaque combat pixels for composition.
module combat_renderer #(
    parameter integer BASE_CELL = 49,
    parameter integer ENEMIES = 8,
    parameter integer TURRETS = 4
)(
    input [6:0] X,
    input [5:0] Y,

    input [TURRETS*7-1:0] turret_cells,
    input [TURRETS-1:0] turret_active,
    input [TURRETS-1:0] turret_animation,
    input [TURRETS*2-1:0] turret_direction_bus,

    input [ENEMIES*7-1:0] enemy_x_bus,
    input [ENEMIES*6-1:0] enemy_y_bus,
    input [ENEMIES-1:0] enemy_active,
    input [ENEMIES-1:0] enemy_blinking,
    input [ENEMIES*2-1:0] enemy_class_bus,

    input [TURRETS*7-1:0] projectile_x_bus,
    input [TURRETS*6-1:0] projectile_y_bus,
    input [TURRETS-1:0] projectile_active,

    input [3:0] base_health,
    input base_destroyed,
    input base_dmg_animation,
    input freeze_active,

    output reg combat_pixel,
    output reg [15:0] combat_colour
);

    localparam BASE_X=8+(BASE_CELL%11)*8;
    localparam BASE_Y=(BASE_CELL/11)*8;
    
    integer i,px,py,cell_num,dx,dy;
    integer bx, by;
    reg base_sprite_pixel;
    reg [127:0] base_row;       // 8*16: for 8 bits of color
    reg [15:0] base_sprite_colour;

    integer lx, ly;
    
    wire [TURRETS-1:0] turret_rom_pixel;
    wire [TURRETS*16-1:0] turret_rom_colour;

    reg enemy_sprite_pixel;
    reg [1:0] current_enemy_class;
    
    genvar tg;
    // TURRET RENDERING
    generate
        for (tg = 0; tg < TURRETS; tg = tg + 1) begin : turret_roms
    
            wire [6:0] rom_cell;
            wire [6:0] rom_x;
            wire [5:0] rom_y;
            wire [6:0] rom_lx;
            wire [5:0] rom_ly;
    
            assign rom_cell =
                turret_cells[tg*7 +: 7];
    
            assign rom_x =
                7'd8 + (rom_cell % 11) * 8;
    
            assign rom_y =
                (rom_cell / 11) * 8;
    
            assign rom_lx =
                X - rom_x;
    
            assign rom_ly =
                Y - rom_y;
    
            turret_sprite_rom turret_rom (
                .direction(turret_direction_bus[tg*2 +: 2]),
                .firing(turret_animation[tg]),
                .pixel_x(rom_lx[2:0]),
                .pixel_y(rom_ly[2:0]),
                .sprite_pixel(turret_rom_pixel[tg]),
                .sprite_colour(turret_rom_colour[tg*16 +: 16])
            );
    
        end
    endgenerate

    always @(*) begin
        combat_pixel=0; combat_colour=0;
        px=0; py=0; cell_num=0; dx=0; dy=0;
        
        // Base sprite rendering
        bx = X - BASE_X;
        by = Y - BASE_Y;
        
        base_sprite_pixel = 1'b0;
        base_sprite_colour = 16'h0000;
        base_row = 128'd0;
        
        if (bx >= 0 && bx < 8 && by >= 0 && by < 8) begin
            /*
             * base_dmg_animation is supplied by base_module.
             *
             * 0: base_2
             * 1: base_2_dmg_low
             */
            if (base_dmg_animation) begin
        
                // base_2_dmg_low
                case (by)
                    0: base_row = 128'h0000000030E330E30000000000000000;
                    1: base_row = 128'h0000000030E3FA8030E361C700000000;
                    2: base_row = 128'h0000003061C761C7FA8061C730E30000;
                    3: base_row = 128'h000030E361C7FA8061C7FCA061C730E3;
                    4: base_row = 128'h000030E361C7FCA0FCA0FCA061C761C7;
                    5: base_row = 128'h30E361C7FCA0FF20F771FCA061C761C7;
                    6: base_row = 128'h30E382204142FCA0FDC5414241424941;
                    7: base_row = 128'h30E34142414282624142414231014142;
                    default: base_row = 128'd0;
                endcase
        
            end
            else begin
        
                // base_2
                case (by)
                    0: base_row = 128'h0000000041244124FA80412400000000;
                    1: base_row = 128'h0000412461C7FA8061C7FCA061C70000;
                    2: base_row = 128'h30E34124FCA0FCA0FCA0FCA061C74124;
                    3: base_row = 128'h30E3FA8061C7FCA0FF20FCA061C7FA80;
                    4: base_row = 128'h412461C7FCA0FF20F771FCA061C7FA80;
                    5: base_row = 128'h412461C7FCA0FF20F771FF20FCA061C7;
                    6: base_row = 128'h310182208220FCA0FDC5FCA082203101;
                    7: base_row = 128'h41423101310182208262822031013101;
                    default: base_row = 128'd0;
                endcase
        
            end
        
            /*
             * Each 128-bit row contains eight RGB565 pixels.
             * Pixel x=0 is stored in the least-significant 16 bits.
             */
            base_sprite_colour = base_row[bx*16 +: 16];
            base_sprite_pixel  = base_sprite_colour != 16'h0000;
        
            if (base_sprite_pixel) begin
                combat_pixel = 1'b1;
        
                if (base_destroyed)
                    combat_colour = 16'h6000;
                else
                    combat_colour = base_sprite_colour;
            end
        end
        
        // TURRET ANIMATION
        // Directional turret rendering
        for (i = 0; i < TURRETS; i = i + 1) begin
        
            cell_num = turret_cells[i*7 +: 7];
        
            px = 8 + (cell_num % 11) * 8;
            py = (cell_num / 11) * 8;
        
            lx = X - px;
            ly = Y - py;
        
            if (turret_active[i] &&
                cell_num < 88 &&
                lx >= 0 && lx < 8 &&
                ly >= 0 && ly < 8 &&
                turret_rom_pixel[i]) begin
        
                combat_pixel = 1'b1;
                combat_colour = turret_rom_colour[i*16 +: 16];
        
            end
        end 
        
        
        // Enemy animation
        for (i=0;i<ENEMIES;i=i+1) begin
            current_enemy_class = enemy_class_bus[i*2 +: 2];
            px=enemy_x_bus[i*7 +: 7]; py=enemy_y_bus[i*6 +: 6];
            lx = X - px;
            ly = Y - py;
            enemy_sprite_pixel = 1'b0;
        
            if (enemy_active[i] &&
                lx >= 0 && lx < 9 &&
                ly >= 0 && ly < 9) begin
        
                case (current_enemy_class)

                    // Class 0: Original enemy
                    2'd0: begin
                        case (ly)
                            2: if (lx >= 3 && lx <= 5) enemy_sprite_pixel = 1'b1;
                            3: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            4: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                            5: if (lx >= 3 && lx <= 5) enemy_sprite_pixel = 1'b1;
                            6: if (lx == 3 || lx == 5) enemy_sprite_pixel = 1'b1;
                        endcase
                    end
                
                    // Class 1: 
                    2'd1: begin
                        case (ly)
                            2: if (lx >= 3 && lx <= 5) enemy_sprite_pixel = 1'b1;
                            3: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                            4: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            5: if (lx >= 3 && lx <= 5) enemy_sprite_pixel = 1'b1;
                            6: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                        endcase
                    end
                
                    // Class 2:
                    2'd2: begin
                        case (ly)
                            1: if (lx == 2 || lx == 6) enemy_sprite_pixel = 1'b1;
                            2: if (lx >= 3 && lx <= 5) enemy_sprite_pixel = 1'b1;
                            3: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                            4: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            5: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            6: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                        endcase
                    end
                
                    // Class 3: enemy_4
                    2'd3: begin
                        case (ly)
                            1: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            2: if (lx == 1 || (lx >= 3 && lx <= 5) || lx == 7) enemy_sprite_pixel = 1'b1;
                            3: if (lx == 1 || lx == 4 || lx == 7) enemy_sprite_pixel = 1'b1;
                            4: if (lx == 1 || (lx >= 2 && lx <= 4) || (lx >= 6 && lx <= 7)) enemy_sprite_pixel = 1'b1;
                            5: if (lx >= 2 && lx <= 6) enemy_sprite_pixel = 1'b1;
                            6: if (lx == 2 || lx == 4 || lx == 6) enemy_sprite_pixel = 1'b1;
                        endcase
                    end
                endcase
                if (enemy_sprite_pixel) begin
                    combat_pixel = 1'b1;
                    // White flash when the enemy takes damage
                    if (enemy_blinking[i]) 
                        combat_colour = 16'hFFFF;
                    else if (freeze_active)
                        combat_colour = 16'b01010_111111_11111;
                    else begin
                        case (current_enemy_class)
                            2'd0: combat_colour = 16'hF800; // Red
                            2'd1: combat_colour = 16'hFD20; // Orange
                            2'd2: combat_colour = 16'h801F; // Purple
                            2'd3: combat_colour = 16'h07E0; // Green
                            default: combat_colour = 16'hF800;
                        endcase
                    end 
                end
            end
        end
        
        for (i=0;i<TURRETS;i=i+1) begin
            px=projectile_x_bus[i*7 +: 7]; py=projectile_y_bus[i*6 +: 6];
            dx=X; dx=dx-px; dy=Y; dy=dy-py;
            if (projectile_active[i] && dx>=-1 && dx<=1 && dy>=-1 && dy<=1) begin
                combat_pixel=1; combat_colour=16'hffe0;
            end
        end
    end
endmodule


// Cosmetic timing only: these registers never apply damage or spend inventory.
// The same 60 Hz game tick drives the explosion and coin brightness.
module powerup_animation_control(
    input clk, reset, tick, wave_active, bomb_pulse, coin_boost_active,
    output reg bomb_active, output reg [6:0] bomb_radius,
    output [1:0] boost_glow
);
    reg [5:0] boost_counter;
    assign boost_glow = boost_counter[5] ? ~boost_counter[4:3] : boost_counter[4:3];

    always @(posedge clk) begin
        if (reset) begin
            bomb_active <= 0;
            bomb_radius <= 0;
            boost_counter <= 0;
        end
        else begin
            // Let the final explosion finish even if it ends the wave.
            if (bomb_pulse && wave_active) begin
                bomb_active <= 1;
                bomb_radius <= 7'd3;
            end
            else if (tick && bomb_active) begin
                if (bomb_radius >= 7'd96) begin
                    bomb_active <= 0;
                    bomb_radius <= 0;
                end
                else
                    bomb_radius <= bomb_radius + 7'd3;
            end

            if (!coin_boost_active)
                boost_counter <= 0;
            else if (tick)
                boost_counter <= boost_counter + 1'b1;
        end
    end
endmodule

// White-hot blast, two shockwaves, and sparks over the battlefield.
module bomb_effect_renderer(
    input [6:0] X, input [5:0] Y, input active, input [6:0] radius,
    output effect_pixel, output reg [15:0] effect_colour
);
    wire [6:0] origin_x = 52;
    wire [5:0] origin_y = 32;
    wire [6:0] distance_x = X >= origin_x ? X - origin_x : origin_x - X;
    wire [5:0] distance_y = Y >= origin_y ? Y - origin_y : origin_y - Y;
    wire [6:0] larger_distance = distance_x >= distance_y ? distance_x : {1'b0, distance_y};
    wire [6:0] smaller_distance = distance_x < distance_y ? distance_x : {1'b0, distance_y};
    // Octagonal circle approximation avoids multiplication and square roots.
    wire [7:0] distance = {1'b0, larger_distance} + ({1'b0, smaller_distance} >> 1);
    wire shimmer = X[1] ^ Y[1] ^ radius[2];
    wire opening_flash = radius <= 9 && (X[0] ^ Y[0]) == radius[0];
    wire main_ring = distance <= radius && distance + 8'd6 >= radius;
    wire [6:0] echo_radius = radius >= 18 ? radius - 7'd18 : 7'd0;
    wire echo_ring = radius >= 21 && distance <= echo_radius && distance + 8'd3 >= echo_radius;
    wire [6:0] core_radius = radius < 18 ? radius + 7'd3 :
                            radius < 36 ? 7'd36 - radius : 7'd0;
    wire fireball = radius < 36 && distance <= core_radius;

    // Eight outward rays: horizontal, vertical, and the four diagonals.
    wire [6:0] diagonal_distance = distance_x >= distance_y ?
                                   distance_x - distance_y : distance_y - distance_x;
    wire spark_ray = distance_x <= 1 || distance_y <= 1 || diagonal_distance <= 1;
    wire sparks = radius < 66 && spark_ray && distance >= radius + 8'd4 && distance <= radius + 8'd11;
    wire embers = radius >= 24 && distance + 8'd18 >= radius && distance + 8'd8 <= radius &&
                  (X[2:0] ^ Y[2:0]) == radius[4:2];
    assign effect_pixel = active && X >= 8 &&
                          (opening_flash || main_ring || echo_ring || fireball || sparks || embers);
    always @(*) begin
        if (opening_flash || sparks)
            effect_colour = 16'b11111_111111_11111;
        else if (main_ring && distance + 8'd1 >= radius)
            effect_colour = 16'b11111_111111_11111;
        else if (fireball)
            effect_colour = shimmer ? 16'b11111_111111_10000 : 16'b11111_101100_00000;
        else if (main_ring)
            effect_colour = shimmer ? 16'b11111_111000_00000 : 16'b11111_011000_00000;
        else if (echo_ring)
            effect_colour = shimmer ? 16'b11111_100000_00000 : 16'b11111_001100_00000;
        else if (radius >= 72)
            effect_colour = 16'b11111_010000_00000;
        else
            effect_colour = shimmer ? 16'b11111_011000_00000 : 16'b10100_001000_00000;
    end
endmodule

