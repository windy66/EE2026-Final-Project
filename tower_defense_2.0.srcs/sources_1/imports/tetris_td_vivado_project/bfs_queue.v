`timescale 1ns / 1ps

// 88-entry synchronous FIFO with combinational front data. clear empties the
// FIFO; the controller supplies the seed through the ordinary enqueue port.
module bfs_queue (
    input wire clk,
    input wire reset,
    input wire clear,
    input wire enqueue,
    input wire [6:0] enqueue_val,
    input wire dequeue,
    output wire [6:0] front_val,
    output wire empty,
    output wire full
);
    reg [6:0] queue [0:87];
    reg [6:0] front, rear;
    reg [6:0] count;

    assign empty = (count == 7'd0);
    assign full = (count == 7'd88);
    assign front_val = empty ? 7'd0 : queue[front];

    wire pop = dequeue && !empty;
    wire push = enqueue && (!full || pop);

    always @(posedge clk) begin
        if (reset || clear) begin
            front <= 7'd0;
            rear <= 7'd0;
            count <= 7'd0;
        end
        else begin
            if (push) begin
                queue[rear] <= enqueue_val;
                rear <= (rear == 7'd87) ? 7'd0 : rear + 1'b1;
            end
            if (pop)
                front <= (front == 7'd87) ? 7'd0 : front + 1'b1;
            case ({push, pop})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                default: count <= count;
            endcase
        end
    end
endmodule
