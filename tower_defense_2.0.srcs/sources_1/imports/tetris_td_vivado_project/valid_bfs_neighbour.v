`timescale 1ns / 1ps

// Directions: 0 up, 1 right, 2 down, 3 left. No row wrapping is allowed.
module valid_bfs_neighbour (
    input wire [6:0] curr_idx,
    input wire [1:0] direction,
    output reg [6:0] neighbour_idx,
    output reg valid
);
    reg [3:0] column;
    reg [3:0] row;

    always @(*) begin
        neighbour_idx = 7'd127;
        valid = 1'b0;
        column = curr_idx % 7'd11;
        row = curr_idx / 7'd11;
        if (curr_idx < 7'd88) begin
            case (direction)
                2'd0: if (row > 0) begin
                    neighbour_idx = curr_idx - 7'd11;
                    valid = 1'b1;
                end
                2'd1: if (column < 10) begin
                    neighbour_idx = curr_idx + 7'd1;
                    valid = 1'b1;
                end
                2'd2: if (row < 7) begin
                    neighbour_idx = curr_idx + 7'd11;
                    valid = 1'b1;
                end
                2'd3: if (column > 0) begin
                    neighbour_idx = curr_idx - 7'd1;
                    valid = 1'b1;
                end
            endcase
        end
    end
endmodule
