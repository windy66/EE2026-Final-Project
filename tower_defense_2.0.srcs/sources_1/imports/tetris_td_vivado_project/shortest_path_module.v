`timescale 1ns / 1ps

// Restartable reverse BFS: find the next step toward BASE_CELL for every cell.
// Verilog-2001 ports are packed buses. Cell i occupies next_cell_bus[i*7 +: 7].
// Pulse start for one clk cycle after the wall map is ready. A new start also
// cancels an in-progress search. Results are valid once busy falls and done
// pulses; they remain stable until the next start/reset.
module shortest_path_module #(
    parameter integer BASE_CELL = 49
) (
    input wire clk,
    input wire reset,
    input wire start,
    input wire [87:0] wall_map,
    output wire busy,
    output wire done,
    output wire [87:0] reachable,
    output wire [615:0] next_cell_bus,
    output wire path_valid
);

    bfs_controller #(.BASE_CELL(BASE_CELL)) controller (
        .clk(clk),
        .reset(reset),
        .start(start),
        .wall_map(wall_map),
        .busy(busy),
        .done(done),
        .reachable(reachable),
        .next_cell_bus(next_cell_bus),
        .path_valid(path_valid)
    );
endmodule
