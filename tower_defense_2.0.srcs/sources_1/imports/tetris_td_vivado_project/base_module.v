`timescale 1ns / 1ps

module base_module(input clk, reset, tick,
                   input repair_pulse, shield_pulse,
                   input [6:0] damage,
                   output reg [3:0] base_health,
                   output reg base_destroyed, output blinking);
    reg [4:0] blink_count;
    reg [2:0] shield_charges;
    assign blinking = blink_count != 0;

    always @(posedge clk) begin
        if (reset) begin
            base_health <= 4'd7;
            base_destroyed <= 0;
            blink_count <= 0;
            shield_charges <= 0;
        end
        else begin
            if (tick && blink_count != 0)
                blink_count <= blink_count - 1'b1;
            if (shield_pulse && !base_destroyed)
                shield_charges <= 3'd3;
            if (repair_pulse && !base_destroyed)
                base_health <= (base_health > 4'd4) ? 4'd7 : (base_health + 4'd3);

            if (damage != 0 && !base_destroyed) begin
                blink_count <= 5'd12;
                if (shield_charges != 0) begin
                    if (damage >= shield_charges)
                        shield_charges <= 0;
                    else
                        shield_charges <= shield_charges - damage[2:0];
                end
                else if (damage >= base_health) begin
                    base_health <= 0;
                    base_destroyed <= 1;
                end
                else begin
                    base_health <= base_health - damage;
                end
            end
        end
    end
endmodule