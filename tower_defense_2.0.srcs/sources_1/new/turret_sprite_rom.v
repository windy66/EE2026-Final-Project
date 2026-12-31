`timescale 1ns / 1ps

module turret_sprite_rom (
    input  [1:0] direction,
    input        firing,
    input  [2:0] pixel_x,
    input  [2:0] pixel_y,
    output reg   sprite_pixel,
    output reg [15:0] sprite_colour
);

    localparam [1:0] DIR_UP_R   = 2'd0;
    localparam [1:0] DIR_DOWN_R = 2'd1;
    localparam [1:0] DIR_DOWN_L = 2'd2;
    localparam [1:0] DIR_UP_L   = 2'd3;

    reg [127:0] row_pixel;

    always @(*) begin
        row_pixel = 128'h0;

        case ({firing, direction, pixel_y})

            // =================================================
            // FIRING SPRITES
            // =================================================

            // UP-RIGHT
            {1'b1, DIR_UP_R, 3'd0}: row_pixel = {
                16'h0000,16'h0000,16'h0000,16'h0000,
                16'h0000,16'h0000,16'h61C7,16'hF820};

            {1'b1, DIR_UP_R, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'hE607,16'hE607,
                16'hABA2,16'hFFFF,16'hF820,16'h61C7};

            {1'b1, DIR_UP_R, 3'd2}: row_pixel = {
                16'h0000,16'hFFFF,16'h0000,16'h7260,
                16'h7260,16'hF820,16'hFFFF,16'h0000};

            {1'b1, DIR_UP_R, 3'd3}: row_pixel = {
                16'h0000,16'hB69A,16'h0000,16'hABA2,
                16'h3A08,16'h7260,16'hABA2,16'h0000};

            {1'b1, DIR_UP_R, 3'd4}: row_pixel = {
                16'h0000,16'hB69A,16'h7260,16'h3A08,
                16'hABA2,16'h7260,16'hE607,16'h0000};

            {1'b1, DIR_UP_R, 3'd5}: row_pixel = {
                16'h0000,16'h0000,16'hFFFF,16'h7260,
                16'h0000,16'h0000,16'hE607,16'h0000};

            {1'b1, DIR_UP_R, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'h0000,16'hB69A,
                16'hB69A,16'hFFFF,16'hABA2,16'h0000};


            // DOWN-RIGHT
            {1'b1, DIR_DOWN_R, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'h0000,16'hB69A,
                16'hB69A,16'hFFFF,16'hABA2,16'h0000};

            {1'b1, DIR_DOWN_R, 3'd2}: row_pixel = {
                16'h0000,16'h0000,16'hFFFF,16'h7260,
                16'h0000,16'h0000,16'hE607,16'h0000};

            {1'b1, DIR_DOWN_R, 3'd3}: row_pixel = {
                16'h0000,16'hB69A,16'h7260,16'h3A08,
                16'hABA2,16'h7260,16'hE607,16'h0000};

            {1'b1, DIR_DOWN_R, 3'd4}: row_pixel = {
                16'h0000,16'hB69A,16'h0000,16'hABA2,
                16'h3A08,16'h7260,16'hABA2,16'h0000};

            {1'b1, DIR_DOWN_R, 3'd5}: row_pixel = {
                16'h0000,16'hFFFF,16'h0000,16'h7260,
                16'h7260,16'hF820,16'hFFFF,16'h0000};

            {1'b1, DIR_DOWN_R, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'hE607,16'hE607,
                16'hABA2,16'hFFFF,16'hF820,16'h61C7};

            {1'b1, DIR_DOWN_R, 3'd7}: row_pixel = {
                16'h0000,16'h0000,16'h0000,16'h0000,
                16'h0000,16'h0000,16'h61C7,16'hF820};


            // DOWN-LEFT
            {1'b1, DIR_DOWN_L, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'hFFFF,16'hB69A,
                16'hB69A,16'h0000,16'hABA2,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd2}: row_pixel = {
                16'h0000,16'hE607,16'h0000,16'h0000,
                16'h7260,16'hFFFF,16'h0000,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd3}: row_pixel = {
                16'h0000,16'hE607,16'h7260,16'hABA2,
                16'h3A08,16'h7260,16'hB69A,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd4}: row_pixel = {
                16'h0000,16'hABA2,16'h7260,16'h3A08,
                16'hABA2,16'h0000,16'hB69A,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd5}: row_pixel = {
                16'h0000,16'hFFFF,16'hF820,16'h7260,
                16'h7260,16'h0000,16'hFFFF,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd6}: row_pixel = {
                16'h61C7,16'hF820,16'hFFFF,16'hABA2,
                16'hE607,16'hE607,16'hABA2,16'h0000};

            {1'b1, DIR_DOWN_L, 3'd7}: row_pixel = {
                16'hF820,16'h61C7,16'h0000,16'h0000,
                16'h0000,16'h0000,16'h0000,16'h0000};


            // UP-LEFT
            {1'b1, DIR_UP_L, 3'd0}: row_pixel = {
                16'hF820,16'h61C7,16'h0000,16'h0000,
                16'h0000,16'h0000,16'h0000,16'h0000};

            {1'b1, DIR_UP_L, 3'd1}: row_pixel = {
                16'h61C7,16'hF820,16'hFFFF,16'hABA2,
                16'hE607,16'hE607,16'hABA2,16'h0000};

            {1'b1, DIR_UP_L, 3'd2}: row_pixel = {
                16'h0000,16'hFFFF,16'hF820,16'h7260,
                16'h7260,16'h0000,16'hFFFF,16'h0000};

            {1'b1, DIR_UP_L, 3'd3}: row_pixel = {
                16'h0000,16'hABA2,16'h7260,16'h3A08,
                16'hABA2,16'h0000,16'hB69A,16'h0000};

            {1'b1, DIR_UP_L, 3'd4}: row_pixel = {
                16'h0000,16'hE607,16'h7260,16'hABA2,
                16'h3A08,16'h7260,16'hB69A,16'h0000};

            {1'b1, DIR_UP_L, 3'd5}: row_pixel = {
                16'h0000,16'hE607,16'h0000,16'h0000,
                16'h7260,16'hFFFF,16'h0000,16'h0000};

            {1'b1, DIR_UP_L, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'hFFFF,16'hB69A,
                16'hB69A,16'h0000,16'hABA2,16'h0000};


            // =================================================
            // COOLDOWN SPRITES
            // =================================================

            // UP-RIGHT
            {1'b0, DIR_UP_R, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'hE607,16'hE607,
                16'hABA2,16'hFFFF,16'h0000,16'h0000};

            {1'b0, DIR_UP_R, 3'd2}: row_pixel = {
                16'h0000,16'hFFFF,16'h0000,16'h7260,
                16'h7260,16'hABA2,16'hFFFF,16'h0000};

            {1'b0, DIR_UP_R, 3'd3}: row_pixel = {
                16'h0000,16'h0000,16'h7D55,16'hE607,
                16'hABA2,16'h7260,16'hABA2,16'h0000};

            {1'b0, DIR_UP_R, 3'd4}: row_pixel = {
                16'h0000,16'h0000,16'h7260,16'h7D55,
                16'hE607,16'h7260,16'hE607,16'h0000};

            {1'b0, DIR_UP_R, 3'd5}: row_pixel = {
                16'h0000,16'h0000,16'hABA2,16'h7260,
                16'h7D55,16'h0000,16'hE607,16'h0000};

            {1'b0, DIR_UP_R, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'h0000,16'h0000,
                16'h0000,16'hFFFF,16'hABA2,16'h0000};


            // DOWN-RIGHT
            {1'b0, DIR_DOWN_R, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'h0000,16'h0000,
                16'h0000,16'hFFFF,16'hABA2,16'h0000};

            {1'b0, DIR_DOWN_R, 3'd2}: row_pixel = {
                16'h0000,16'h0000,16'hABA2,16'h7260,
                16'h7D55,16'h0000,16'hE607,16'h0000};

            {1'b0, DIR_DOWN_R, 3'd3}: row_pixel = {
                16'h0000,16'h0000,16'h7260,16'h7D55,
                16'hE607,16'h7260,16'hE607,16'h0000};

            {1'b0, DIR_DOWN_R, 3'd4}: row_pixel = {
                16'h0000,16'h0000,16'h7D55,16'hE607,
                16'hABA2,16'h7260,16'hABA2,16'h0000};

            {1'b0, DIR_DOWN_R, 3'd5}: row_pixel = {
                16'h0000,16'hFFFF,16'h0000,16'h7260,
                16'h7260,16'hABA2,16'hFFFF,16'h0000};

            {1'b0, DIR_DOWN_R, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'hE607,16'hE607,
                16'hABA2,16'hFFFF,16'h0000,16'h0000};


            // DOWN-LEFT
            {1'b0, DIR_DOWN_L, 3'd1}: row_pixel = {
                16'h0000,16'hABA2,16'hFFFF,16'h0000,
                16'h0000,16'h0000,16'hABA2,16'h0000};

            {1'b0, DIR_DOWN_L, 3'd2}: row_pixel = {
                16'h0000,16'hE607,16'h0000,16'h7D55,
                16'h7260,16'hABA2,16'h0000,16'h0000};

            {1'b0, DIR_DOWN_L, 3'd3}: row_pixel = {
                16'h0000,16'hE607,16'h7260,16'hE607,
                16'h7D55,16'h7260,16'h0000,16'h0000};

            {1'b0, DIR_DOWN_L, 3'd4}: row_pixel = {
                16'h0000,16'hABA2,16'h7260,16'hABA2,
                16'hE607,16'h7D55,16'h0000,16'h0000};

            {1'b0, DIR_DOWN_L, 3'd5}: row_pixel = {
                16'h0000,16'hFFFF,16'hABA2,16'h7260,
                16'h7260,16'h0000,16'hFFFF,16'h0000};

            {1'b0, DIR_DOWN_L, 3'd6}: row_pixel = {
                16'h0000,16'h0000,16'hFFFF,16'hABA2,
                16'hE607,16'hE607,16'hABA2,16'h0000};


            // UP-LEFT
            {1'b0, DIR_UP_L, 3'd1}: row_pixel = {
                16'h0000,16'h0000,16'hFFFF,16'hABA2,
                16'hE607,16'hE607,16'hABA2,16'h0000};

            {1'b0, DIR_UP_L, 3'd2}: row_pixel = {
                16'h0000,16'hFFFF,16'hABA2,16'h7260,
                16'h7260,16'h0000,16'hFFFF,16'h0000};

            {1'b0, DIR_UP_L, 3'd3}: row_pixel = {
                16'h0000,16'hABA2,16'h7260,16'hABA2,
                16'hE607,16'h7D55,16'h0000,16'h0000};

            {1'b0, DIR_UP_L, 3'd4}: row_pixel = {
                16'h0000,16'hE607,16'h7260,16'hE607,
                16'h7D55,16'h7260,16'h0000,16'h0000};

            {1'b0, DIR_UP_L, 3'd5}: row_pixel = {
                16'h0000,16'hE607,16'h0000,16'h7D55,
                16'h7260,16'hABA2,16'h0000,16'h0000};

            {1'b0, DIR_UP_L, 3'd6}: row_pixel = {
                16'h0000,16'hABA2,16'hFFFF,16'h0000,
                16'h0000,16'h0000,16'hABA2,16'h0000};

            default:
                row_pixel = 128'h0;

        endcase

        sprite_colour = row_pixel[(7 - pixel_x) * 16 +: 16];
        sprite_pixel  = (sprite_colour != 16'h0000);
    end

endmodule