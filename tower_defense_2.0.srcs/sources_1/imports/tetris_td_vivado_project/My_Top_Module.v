`timescale 1ns / 1ps
// Basys3 + PmodOLED on JB.
// Uses the official Digilent MouseCtl + Ps2Interface (VHDL) and Oled_Display (Verilog)
// along with oled_mouse_setup and flexi_clock (6.25 MHz OLED clock).

module My_Top_Module #(parameter CLOCK_HZ=100000000, BUILD_SECONDS=60, GAME_HZ=60)
 (input basys_clock, BTNC, BTNU, BTND, BTNL, BTNR, input [15:0]SW,
  inout ps2_clk, ps2_data, output [7:0] JB, output [7:0] SEG,
  output [3:0] AN, output [15:0] LED);

 // Deterministic power-on reset also resets every control/inventory register.
 reg [31:0] power_count=0;
 reg power_ready=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] reset_sync=2'b11;
 always @(posedge basys_clock) begin
  reset_sync<={reset_sync[0],BTNC};
  if(!power_ready) begin
   if(power_count>=CLOCK_HZ/100) power_ready<=1;
   else power_count<=power_count+1'b1;
  end
 end
 wire reset=!power_ready || reset_sync[1];

wire rotate_press;
wire cancel_press;
wire rotate_level;
wire left_level;
wire right_level;

wire menu_left_press;
wire menu_right_press;

 td_button #(.CLOCK_HZ(CLOCK_HZ)) rotate_button
  (.clk(basys_clock),.reset(reset),.button(BTNU),.pressed(rotate_press),.level(rotate_level));
 td_button #(.CLOCK_HZ(CLOCK_HZ)) cancel_button
  (.clk(basys_clock),.reset(reset),.button(BTND),.pressed(cancel_press),.level());
td_button #(.CLOCK_HZ(CLOCK_HZ)) menu_left_button
  (.clk(basys_clock),
   .reset(reset),
   .button(BTNL),
   .pressed(menu_left_press),
   .level(left_level));
td_button #(.CLOCK_HZ(CLOCK_HZ)) menu_right_button
  (.clk(basys_clock),
   .reset(reset),
   .button(BTNR),
   .pressed(menu_right_press),
   .level(right_level));


 (* ASYNC_REG="TRUE" *) reg sw_meta,sw_sync;
 always @(posedge basys_clock) begin
    if (reset) begin
        sw_meta <= 0;
        sw_sync <= 0;
    end
  else begin
        sw_meta <= SW[0];
        sw_sync <= sw_meta;
    end
 end

 

 // Mouse bounds and initial coordinate setup (max_x=95, max_y=63, x=48, y=32)
 wire [11:0] mouse_value;
 wire set_mouse_x, set_mouse_y, set_mouse_max_x, set_mouse_max_y, mouse_ready;
 oled_mouse_setup mouse_init (
  .basys_clock(basys_clock),
  .reset(reset),
  .mouse_value(mouse_value),
  .set_mouse_x(set_mouse_x),
  .set_mouse_y(set_mouse_y),
  .set_mouse_max_x(set_mouse_max_x),
  .set_mouse_max_y(set_mouse_max_y),
  .setup_done(mouse_ready)
 );

 wire [11:0] raw_xpos, raw_ypos;
 wire [6:0] mouse_x = raw_xpos[6:0];
 wire [5:0] mouse_y = raw_ypos[5:0];
 wire mouse_left, mouse_right, mouse_middle, mouse_event;
 wire [3:0] mouse_z;

 // Official Digilent MouseCtl (instantiates Ps2Interface internally)
 MouseCtl #(
  .SYSCLK_FREQUENCY_HZ(CLOCK_HZ),
  .CHECK_PERIOD_MS(500),
  .TIMEOUT_PERIOD_MS(100)
 ) mouse (
  .clk(basys_clock),
  .rst(reset),
  .xpos(raw_xpos),
  .ypos(raw_ypos),
  .zpos(mouse_z),
  .left(mouse_left),
  .middle(mouse_middle),
  .right(mouse_right),
  .new_event(mouse_event),
  .value(mouse_value),
  .setx(set_mouse_x),
  .sety(set_mouse_y),
  .setmax_x(set_mouse_max_x),
  .setmax_y(set_mouse_max_y),
  .ps2_clk(ps2_clk),
  .ps2_data(ps2_data)
 );

 reg previous_left,previous_right;
 always @(posedge basys_clock) begin
  if(reset) begin previous_left<=0;previous_right<=0;end
  else if(mouse_event) begin previous_left<=mouse_left;previous_right<=mouse_right;end
 end
 wire left_press=mouse_event && mouse_left && !previous_left;
 wire right_press=mouse_event && mouse_right && !previous_right;

 // 6.25 MHz clock for Oled_Display (100 MHz / (2 * (7 + 1)) = 6.25 MHz)
 wire clk_6p25m;
 flexi_clock oled_clk_gen (
  .clk(basys_clock),
  .my_m_value(32'd7),
  .reset(!power_ready),
  .my_clk(clk_6p25m)
 );

 wire [12:0] pixel_index;
 wire frame_begin, sending_pixels, sample_pixel;
 wire [15:0] start_colour,game_colour,display_colour;
 wire is_running,restart_game;
 wire [1:0] difficulty;

 start_screen menu
  (.basys_clock(basys_clock),.reset(reset),.restart_game(restart_game),
   .BTNC(rotate_level),.BTNL(left_level),.BTNR(right_level),
   .mouse_x(mouse_x),.mouse_y({1'b0,mouse_y}),
   .mouse_click(left_press && mouse_ready),.my_pixel_index(pixel_index),
   .is_running(is_running),.difficulty_mode(difficulty),.oled_colour(start_colour));

 game_program #(.CLOCK_HZ(CLOCK_HZ),.BUILD_SECONDS(BUILD_SECONDS),.GAME_HZ(GAME_HZ)) game
  (.basys_clock(basys_clock),.oled_clock(clk_6p25m),.reset(reset),.is_running(is_running),.difficulty(difficulty),
   .rotate_press(rotate_press),.cancel_press(cancel_press), .menu_left_press(menu_left_press), .menu_right_press(menu_right_press),
   .mouse_x(mouse_x),.mouse_y(mouse_y),.mouse_left(mouse_left),
   .left_press(left_press),.right_press(right_press),.mouse_event(mouse_event),.mouse_z(mouse_z),
   .SW(sw_sync),.my_pixel_index(pixel_index),.frame_begin(frame_begin),
   .oled_colour(game_colour),.SEG(SEG),.AN(AN),.restart_game(restart_game),.LED(LED));

 wire [6:0] X;
 wire [5:0] Y;
 coordination coords(.my_pixel_index(pixel_index),.X(X),.Y(Y));
 wire menu_cursor=(X>=mouse_x && X<mouse_x+2) && (Y>=mouse_y && Y<mouse_y+2);
 assign display_colour=is_running ? game_colour : menu_cursor ? 16'hffff : start_colour;

 // Keep the panel powered during a game reset; only FPGA power-on resets it.
 assign JB[2] = 1'b0;
 Oled_Display oled (
  .clk(clk_6p25m),
  .reset(!power_ready),
  .frame_begin(frame_begin),
  .sending_pixels(sending_pixels),
  .sample_pixel(sample_pixel),
  .pixel_index(pixel_index),
  .pixel_data(display_colour),
  .cs(JB[0]),
  .sdin(JB[1]),
  .sclk(JB[3]),
  .d_cn(JB[4]),
  .resn(JB[5]),
  .vccen(JB[6]),
  .pmoden(JB[7])
 );
endmodule
