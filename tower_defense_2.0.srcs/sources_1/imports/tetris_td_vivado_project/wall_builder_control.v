`timescale 1ns / 1ps

module wall_builder_control #(parameter integer BASE_CELL = 49)
    (input clk, reset, build_active,
     input [3:0] selected_item,
     input spike_selected,
     input [175:0] spike_uses,
     input [6:0] mouse_x, input [5:0] mouse_y,
     input left_press, right_press, rotate_press, mouse_event,
     input [3:0] mouse_z, input ui_blocked,
     output reg placement_ok, output reg [3:0] placement_item,
     output reg turret_pickup_ok,
     output reg spike_place_request, output reg [6:0] spike_place_tile,
     output busy, output reg invalid_pulse,
     output [263:0] grid_data, output reg [87:0] wall_map,
     output reg [27:0] turret_cells, output reg [3:0] turret_active,
     output reg [1:0] held_rotation,
     output reg ripple_start, output reg [6:0] ripple_x,
     output reg [5:0] ripple_y, output reg [2:0] ripple_block);

    localparam IDLE = 2'd0, LAUNCH = 2'd1, WAIT_PATH = 2'd2, ACK = 2'd3;
    reg [1:0] state;
    reg [2:0] grid [0:87];
    reg [3:0] previous_item;
    genvar g;
    generate
        for (g=0; g<88; g=g+1) begin : export_cells
            assign grid_data[g*3 +: 3] = grid[g];
        end
    endgenerate
    assign busy = (state != IDLE);

    wire [15:0] held_mask;
    wire [1:0] geometry_rotation = (selected_item != previous_item) ?
                                   2'd0 : held_rotation;
    block_renderer geometry
        (.X(7'd0), .Y(6'd0), .cursor_x(7'd0), .cursor_y(6'd0),
         .tetris_block(selected_item <= 7 ? selected_item[2:0] : 3'd0),
         .rotation(geometry_rotation), .mouse_z(4'd0), .mouse_event(1'b0),
         .build_active(1'b0), .next_rotation(), .cursor_pixel(),
         .block_colour(), .shape_mask(held_mask));

    integer base_col, base_row, r, c, idx, width_cells, height_cells, slot;
    reg geometry_valid, free_slot_found, turret_on_cell, spike_valid;
    reg [1:0] free_slot, hovered_turret_slot;
    reg [87:0] proposed_cells;
    wire [6:0] hovered_cell = (mouse_y / 8) * 11 + ((mouse_x - 8) / 8);

    always @(*) begin
        base_col = 0;
        base_row = mouse_y / 8;
        idx = 0;
        width_cells = 0;
        height_cells = 0;
        proposed_cells = 88'd0;
        free_slot_found = 1'b0;
        free_slot = 0;
        turret_on_cell = 1'b0;
        hovered_turret_slot = 0;
        if (mouse_x >= 8 && mouse_x < 96)
            base_col = (mouse_x - 8) / 8;
        idx = base_row * 11 + base_col;

        for (slot = 0; slot < 4; slot = slot + 1) begin
            if (!turret_active[slot] && !free_slot_found) begin
                free_slot_found = 1'b1;
                free_slot = slot;
            end
            if (turret_active[slot] && turret_cells[slot*7 +: 7] == idx) begin
                turret_on_cell = 1'b1;
                hovered_turret_slot = slot[1:0];
            end
        end

        spike_valid = spike_selected && !ui_blocked && mouse_x >= 8 && mouse_x < 96 &&
                      hovered_cell != 0 && hovered_cell != BASE_CELL &&
                      !wall_map[hovered_cell] && (spike_uses[hovered_cell * 2 +: 2] == 0);

        geometry_valid = build_active && !ui_blocked && mouse_x >= 8 &&
                         mouse_x < 96 && selected_item >= 1 && selected_item <= 8;

        if (selected_item == 8) begin
            width_cells = 1;
            height_cells = 1;
            // Turret can ONLY be placed on an existing wall cell without a turret
            if (!free_slot_found || idx == 0 || idx == BASE_CELL ||
                !wall_map[idx] || turret_on_cell)
                geometry_valid = 1'b0;
            proposed_cells[idx] = 1'b1;
        end
        else begin
            for (r = 0; r < 4; r = r + 1) begin
                for (c = 0; c < 4; c = c + 1) begin
                    if (held_mask[r*4+c]) begin
                        if (c+1 > width_cells) width_cells = c+1;
                        if (r+1 > height_cells) height_cells = r+1;
                        if (base_col+c >= 11 || base_row+r >= 8)
                            geometry_valid = 1'b0;
                        else begin
                            idx = (base_row+r)*11 + base_col+c;
                            proposed_cells[idx] = 1'b1;
                            if (idx == 0 || idx == BASE_CELL || wall_map[idx] ||
                                spike_uses[idx * 2 +: 2] != 0)
                                geometry_valid = 1'b0;
                        end
                    end
                end
            end
            if (held_mask == 0) geometry_valid = 1'b0;
        end
    end

    reg [87:0] candidate_map, pending_cells;
    reg [3:0] pending_item;
    reg [1:0] pending_slot;
    reg [6:0] pending_turret_cell, pending_x;
    reg [5:0] pending_y;
    reg path_start;
    wire path_busy, path_done, path_valid;
    shortest_path_module #(.BASE_CELL(BASE_CELL)) candidate_route
        (.clk(clk), .reset(reset), .start(path_start), .wall_map(candidate_map),
         .busy(path_busy), .done(path_done), .reachable(), .next_cell_bus(),
         .path_valid(path_valid));

    integer i;
    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            previous_item <= 0;
            held_rotation <= 0;
            placement_ok <= 0;
            placement_item <= 0;
            turret_pickup_ok <= 0;
            spike_place_request <= 0;
            spike_place_tile <= 0;
            invalid_pulse <= 0;
            wall_map <= 0;
            turret_cells <= {4{7'd127}};
            turret_active <= 0;
            candidate_map <= 0;
            pending_cells <= 0;
            pending_item <= 0;
            pending_slot <= 0;
            pending_turret_cell <= 0;
            pending_x <= 0;
            pending_y <= 0;
            path_start <= 0;
            ripple_start <= 0;
            ripple_x <= 0;
            ripple_y <= 0;
            ripple_block <= 0;
            for (i=0; i<88; i=i+1) grid[i] <= 0;
        end
        else begin
            // CRITICAL: Clear all one-cycle strobe pulses on every clock edge!
            placement_ok <= 0;
            turret_pickup_ok <= 0;
            spike_place_request <= 0;
            invalid_pulse <= 0;
            path_start <= 0;
            ripple_start <= 0;
            previous_item <= selected_item;

            if (!build_active || selected_item != previous_item || right_press)
                held_rotation <= 0;
            else if (!busy && selected_item >= 1 && selected_item <= 7) begin
                if (rotate_press) held_rotation <= held_rotation + 1'b1;
                else if (mouse_event && mouse_z != 0)
                    held_rotation <= held_rotation + mouse_z[1:0];
            end

            case (state)
                IDLE: begin
                    // Right-click on an active turret picks it up (only when hand is empty)
                    if (build_active && right_press && !left_press && !ui_blocked &&
                        selected_item == 0 && !spike_selected &&
                        mouse_x >= 8 && mouse_x < 96 && turret_on_cell) begin
                        turret_active[hovered_turret_slot] <= 1'b0;
                        turret_cells[hovered_turret_slot*7 +: 7] <= 7'd127;
                        turret_pickup_ok <= 1'b1;
                        ripple_start <= 1'b1;
                        ripple_x <= 8 + base_col * 8 + 4;
                        ripple_y <= base_row * 8 + 4;
                        ripple_block <= 3'd1;
                        state <= ACK;
                    end
                    else if (left_press && !right_press && !ui_blocked && spike_selected) begin
                        if (spike_valid) begin
                            spike_place_request <= 1'b1;
                            spike_place_tile <= hovered_cell;
                            ripple_start <= 1'b1;
                            ripple_x <= 8 + base_col * 8 + 4;
                            ripple_y <= base_row * 8 + 4;
                            ripple_block <= 3'd3;
                            state <= ACK;
                        end
                        else invalid_pulse <= 1'b1;
                    end
                    else if (build_active && left_press && !right_press &&
                             !ui_blocked && selected_item != 0) begin
                        if (geometry_valid) begin
                            pending_cells <= proposed_cells;
                            candidate_map <= wall_map | proposed_cells;
                            pending_item <= selected_item;
                            pending_slot <= free_slot;
                            pending_turret_cell <= base_row*11 + base_col;
                            pending_x <= 8 + base_col*8 + width_cells*4;
                            pending_y <= base_row*8 + height_cells*4;
                            state <= LAUNCH;
                        end
                        else invalid_pulse <= 1'b1;
                    end
                end
                LAUNCH: begin
                    path_start <= 1'b1;
                    state <= WAIT_PATH;
                end
                WAIT_PATH: begin
                    if (path_done) begin
                        if (path_valid && build_active && selected_item == pending_item) begin
                            wall_map <= candidate_map;
                            if (pending_item == 8) begin
                                turret_cells[pending_slot*7 +: 7] <= pending_turret_cell;
                                turret_active[pending_slot] <= 1'b1;
                            end
                            else begin
                                for (i=0; i<88; i=i+1)
                                    if (pending_cells[i]) grid[i] <= pending_item[2:0];
                            end
                            placement_ok <= 1'b1;
                            placement_item <= pending_item;
                            ripple_start <= 1'b1;
                            ripple_x <= pending_x;
                            ripple_y <= pending_y;
                            ripple_block <= (pending_item == 8) ? 3'd5 : pending_item[2:0];
                            held_rotation <= 0;
                        end
                        else if (build_active) invalid_pulse <= 1'b1;
                        state <= ACK;
                    end
                end
                ACK: state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule