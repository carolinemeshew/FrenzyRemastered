module player_animation(
    input wire CLOCK_50,
    input wire reset_n,
    input wire moving,
    input wire facing_right,
    input wire shooting,
    output reg [3:0] frame_select
);
    reg [22:0] animation_counter;
    reg [1:0] animation_step;
    // Hold the shooting pose after the one-cycle fire pulse.
    reg [22:0] shooting_counter;
    reg shooting_active;
    reg shooting_direction;
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            animation_counter <= 23'd0;
            animation_step <= 2'd0;
            shooting_counter <= 23'd0;
            shooting_active <= 1'b0;
            shooting_direction <= 1'b1;
        end
        else begin
            // --------------------------------------------
            // SHOOTING FRAME TIMER
            // --------------------------------------------
            if (shooting && !moving) begin
                shooting_active <= 1'b1;
                shooting_counter <= 23'd0;
                shooting_direction <= facing_right;
            end
            else if (shooting_active) begin
                if (shooting_counter == 23'd4999999) begin
                    shooting_counter <= 23'd0;
                    shooting_active <= 1'b0;
                end
                else begin
                    shooting_counter <= shooting_counter + 1'b1;
                end
            end
            else begin
                shooting_counter <= 23'd0;
            end
            // --------------------------------------------
            // WALKING ANIMATION TIMER
            // --------------------------------------------
            if (!moving || shooting_active || shooting) begin
                animation_counter <= 23'd0;
                animation_step <= 2'd0;
            end
            else if (animation_counter == 23'd4999999) begin
                animation_counter <= 23'd0;
                animation_step <= animation_step + 2'd1;
            end
            else begin
                animation_counter <= animation_counter + 1'b1;
            end
        end
    end
    // --------------------------------------------
    // FRAME SELECTION
    // --------------------------------------------
    always @(*) begin
        if (shooting_active) begin
            if (shooting_direction)
                frame_select = 4'd9;
            else
                frame_select = 4'd4;
        end
        else if (!moving) begin
            if (facing_right)
                frame_select = 4'd5;
            else
                frame_select = 4'd0;
        end
        else if (facing_right) begin
            case (animation_step)
                2'd0: frame_select = 4'd6;
                2'd1: frame_select = 4'd7;
                2'd2: frame_select = 4'd8;
                2'd3: frame_select = 4'd7;
                default: frame_select = 4'd6;
            endcase
        end
        else begin
            case (animation_step)
                2'd0: frame_select = 4'd1;
                2'd1: frame_select = 4'd2;
                2'd2: frame_select = 4'd3;
                2'd3: frame_select = 4'd2;
                default: frame_select = 4'd1;
            endcase
        end
    end
endmodule