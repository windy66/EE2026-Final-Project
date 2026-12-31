`timescale 1ns / 1ps

// Breadth-first search on an 11-column, 8-row board. Search proceeds outward
// from the base: the cell which discovers a neighbour is its next hop home.
// 0..87 are board indices; 127 means no route. The base points to itself.
module bfs_controller #(
    parameter integer BASE_CELL = 49
) (
    input wire clk,
    input wire reset,
    input wire start,
    input wire [87:0] wall_map,
    output reg busy,
    output reg done,
    output reg [87:0] reachable,
    output wire [615:0] next_cell_bus,
    output wire path_valid
);

    localparam [2:0] IDLE = 3'd0, SEED = 3'd1, POP = 3'd2,
                     CHECK = 3'd3, FINISH = 3'd4;
    localparam [6:0] BASE_INDEX = BASE_CELL;
    reg [2:0] state;
    reg [87:0] walls;
    reg [6:0] next_hop [0:87];
    reg [6:0] current_idx;
    reg [1:0] direction;
    integer i;

    genvar cell_number;
    generate
        for (cell_number = 0; cell_number < 88; cell_number = cell_number + 1) begin : export_next_hops
            assign next_cell_bus[cell_number * 7 +: 7] = next_hop[cell_number];
        end
    endgenerate

    // Partial discovery during a search must not release enemies into play.
    assign path_valid = !busy && reachable[0];

    wire [6:0] neighbour_idx;
    wire neighbour_valid;
    valid_bfs_neighbour neighbour (
        .curr_idx(current_idx),
        .direction(direction),
        .neighbour_idx(neighbour_idx),
        .valid(neighbour_valid)
    );

    wire [6:0] queue_front;
    wire queue_empty, queue_full;
    wire discover = (state == CHECK) && neighbour_valid &&
                    !walls[neighbour_idx] && !reachable[neighbour_idx];
    wire queue_enqueue = (state == SEED) || discover;
    wire [6:0] queue_value = (state == SEED) ? BASE_INDEX : neighbour_idx;
    wire queue_dequeue = (state == POP) && !queue_empty;

    bfs_queue queue (
        .clk(clk),
        .reset(reset),
        .clear(start),
        .enqueue(queue_enqueue),
        .enqueue_val(queue_value),
        .dequeue(queue_dequeue),
        .front_val(queue_front),
        .empty(queue_empty),
        .full(queue_full)
    );

    // Each cell is marked reachable on the same edge it is enqueued, so it
    // cannot enter the queue twice. With 88 cells, the 88-entry queue cannot
    // overflow during this search.
    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            busy <= 1'b0;
            done <= 1'b0;
            reachable <= 88'd0;
            walls <= 88'd0;
            current_idx <= 7'd0;
            direction <= 2'd0;
            for (i = 0; i < 88; i = i + 1)
                next_hop[i] <= 7'd127;
        end
        else if (start) begin
            // Start has priority even while busy: discard every old result
            // and clear the queue before seeding the replacement search.
            busy <= 1'b1;
            done <= 1'b0;
            reachable <= 88'd0;
            walls <= wall_map;
            current_idx <= BASE_INDEX;
            direction <= 2'd0;
            for (i = 0; i < 88; i = i + 1)
                next_hop[i] <= 7'd127;
            if ((BASE_CELL >= 0) && (BASE_CELL < 88) && !wall_map[BASE_CELL])
                state <= SEED;
            else
                state <= FINISH;
        end
        else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    busy <= 1'b0;
                end

                SEED: begin
                    reachable[BASE_INDEX] <= 1'b1;
                    next_hop[BASE_INDEX] <= BASE_INDEX;
                    state <= POP;
                end

                POP: begin
                    if (queue_empty)
                        state <= FINISH;
                    else begin
                        current_idx <= queue_front;
                        direction <= 2'd0;
                        state <= CHECK;
                    end
                end

                CHECK: begin
                    if (discover) begin
                        reachable[neighbour_idx] <= 1'b1;
                        next_hop[neighbour_idx] <= current_idx;
                    end
                    if (direction == 2'd3)
                        state <= POP;
                    else
                        direction <= direction + 1'b1;
                end

                FINISH: begin
                    busy <= 1'b0;
                    done <= 1'b1;
                    state <= IDLE;
                end

                default: begin
                    state <= IDLE;
                    busy <= 1'b0;
                    reachable <= 88'd0;
                    for (i = 0; i < 88; i = i + 1)
                        next_hop[i] <= 7'd127;
                end
            endcase
        end
    end
endmodule
