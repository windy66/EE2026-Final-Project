`timescale 1ns / 1ps

// Request/acknowledge transfer of a complete scene between clock domains.
// Copy a completed scene at frame_begin, then request the next snapshot.
// The payload stays stable until the destination consumes it.
// Visible mouse, shop and board changes have about one frame of latency.
// Assumes the OLED driver asserts frame_begin before sampling frame pixels.

module wall_frame_snapshot #(parameter integer WIDTH = 579)
                           (input basys_clock, reset,
                            input oled_clock, oled_reset, frame_begin,
                            input [WIDTH-1:0] live_scene,
                            output reg [WIDTH-1:0] display_scene);

    reg request_toggle, acknowledge_toggle;
    (* ASYNC_REG = "TRUE" *) reg request_meta, request_sync;
    (* ASYNC_REG = "TRUE" *) reg acknowledge_meta, acknowledge_sync;
    reg [WIDTH-1:0] saved_scene;
    reg previous_frame;

    always @ (posedge basys_clock) begin
        if (reset) begin
            request_meta <= 0;
            request_sync <= 0;
            acknowledge_toggle <= 0;
            saved_scene <= 0;
        end
        else begin
            request_meta <= request_toggle;
            request_sync <= request_meta;
            if (request_sync != acknowledge_toggle) begin
                saved_scene <= live_scene;
                acknowledge_toggle <= request_sync;
            end
        end
    end

    always @ (posedge oled_clock) begin
        if (oled_reset) begin
            acknowledge_meta <= 0;
            acknowledge_sync <= 0;
            request_toggle <= 0;
            previous_frame <= 0;
            display_scene <= 0;
        end
        else begin
            acknowledge_meta <= acknowledge_toggle;
            acknowledge_sync <= acknowledge_meta;
            previous_frame <= frame_begin;
            if (frame_begin && !previous_frame &&
                (acknowledge_sync == request_toggle)) begin
                display_scene <= saved_scene;
                request_toggle <= ~request_toggle;
            end
        end
    end
endmodule
