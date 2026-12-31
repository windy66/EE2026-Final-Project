`timescale 1ns / 1ps
// Original class mapping, driven by td_combat's deterministic LFSR.
module enemy_class_randomizer(
    input  [15:0] RANDOM_VALUE,
    input  [6:0]  LEVEL,
    output reg [1:0] ENEMY_CLASS
);

    reg [7:0] roll;
    reg [7:0] class1_limit;
    reg [7:0] class2_limit;
    reg [7:0] class3_limit;

    always @(*) begin
        roll = RANDOM_VALUE[7:0];

        // Enemy probabilities increase with LEVEL.
        // Values are capped to keep the total below 256.
        class1_limit = 8'd64 + (LEVEL >> 1);     // roughly 25%+ - 40%
        class2_limit = 8'd24 + LEVEL;           // roughly 9%+ - 27%
        class3_limit = 8'd4  + LEVEL >> 1;      // roughly 3%+ - 20%

        if (class1_limit > 8'd110)
            class1_limit = 8'd110;

        if (class2_limit > 8'd70)
            class2_limit = 8'd70;

        if (class3_limit > 8'd50)
            class3_limit = 8'd50;

        if (roll < class3_limit)
            ENEMY_CLASS = 2'b11;       // Class 3: hardest
        else if (roll < class3_limit + class2_limit)
            ENEMY_CLASS = 2'b10;       // Class 2
        else if (roll < class3_limit + class2_limit + class1_limit)
            ENEMY_CLASS = 2'b01;       // Class 1
        else
            ENEMY_CLASS = 2'b00;       // Class 0: easiest
    end

endmodule
