`timescale 1ns / 1ps

module oled_mouse_setup (input basys_clock, reset,
                         output reg [11:0] mouse_value,
                         output reg set_mouse_x, set_mouse_y,
                         output reg set_mouse_max_x, set_mouse_max_y,
                         output setup_done);

    reg [2:0] setup_step;
    assign setup_done = (setup_step == 4);

    always @ (posedge basys_clock) begin
        if (reset)
            setup_step <= 0;
        else if (setup_step < 4)
            setup_step <= setup_step + 1'b1;
    end

    always @ (*) begin
        mouse_value = 0;
        set_mouse_x = 0;
        set_mouse_y = 0;
        set_mouse_max_x = 0;
        set_mouse_max_y = 0;
        if (!reset) begin
            case (setup_step)
                0 : begin mouse_value = 12'd95; set_mouse_max_x = 1; end
                1 : begin mouse_value = 12'd63; set_mouse_max_y = 1; end
                2 : begin mouse_value = 12'd48; set_mouse_x = 1; end
                3 : begin mouse_value = 12'd32; set_mouse_y = 1; end
                default : begin end
            endcase
        end
    end
endmodule
