module skeleton(
    input CLOCK_50,
    input reset_n,
    input spawn_skeleton,
    input movement_enable,
    input [9:0] spawn_x,
    input [9:0] spawn_y,
    input [9:0] player_x,
    input [9:0] player_y,
    input move_left_allowed,
    input move_right_allowed,
    input move_up_allowed,
    input move_down_allowed,
	 input player_visible,
    input laser_ready,
    output reg [9:0] skeleton_x,
    output reg [9:0] skeleton_y,
    output reg moving,
    output wire facing_right,
    output reg facing_back,
    output reg [9:0] next_x,
    output reg [9:0] next_y,
	 output wire shooting,
    output wire fire,
    output wire [9:0] shot_x,
    output wire [9:0] shot_y,
    output wire [3:0] shot_dir
);
	 // ------------------------------------------------------------
    // Fixed skeleton shooting configuration
    // ------------------------------------------------------------
    localparam [26:0] FIRST_SHOT_DELAY = 27'd100000000; // 2.0 s
    localparam [26:0] SHOT_COOLDOWN    = 27'd75000000;  // 1.5 s
    localparam ALLOW_DIAGONAL = 1;
    reg [19:0] move_counter;
    reg [9:0] horizontal_distance;
    reg [9:0] vertical_distance;
	 reg skeleton_last_facing_right;
    // Calculate distance from player.
    always @(*) begin
        if (player_x >= skeleton_x)
            horizontal_distance = player_x - skeleton_x;
        else
            horizontal_distance = skeleton_x - player_x;
        if (player_y >= skeleton_y)
            vertical_distance = player_y - skeleton_y;
        else
            vertical_distance = skeleton_y - player_y;
    end
    // Select the direction that brings the skeleton closer.
    // If its preferred direction is blocked, try the other axis.
    always @(*) begin
        next_x = skeleton_x;
        next_y = skeleton_y;
        if (horizontal_distance >= vertical_distance) begin
            if ((player_x < skeleton_x) && move_left_allowed)
                next_x = skeleton_x - 10'd2;
            else if ((player_x > skeleton_x) && move_right_allowed)
                next_x = skeleton_x + 10'd2;
            else if ((player_y < skeleton_y) && move_up_allowed)
                next_y = skeleton_y - 10'd2;
            else if ((player_y > skeleton_y) && move_down_allowed)
                next_y = skeleton_y + 10'd2;
        end
        else begin
            if ((player_y < skeleton_y) && move_up_allowed)
                next_y = skeleton_y - 10'd2;
            else if ((player_y > skeleton_y) && move_down_allowed)
                next_y = skeleton_y + 10'd2;
            else if ((player_x < skeleton_x) && move_left_allowed)
                next_x = skeleton_x - 10'd2;
            else if ((player_x > skeleton_x) && move_right_allowed)
                next_x = skeleton_x + 10'd2;
        end
    end
    // Movement timing and position.
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            skeleton_x <= 10'd0;
            skeleton_y <= 10'd0;
            move_counter <= 20'd0;
            moving <= 1'b0;
            facing_back <= 1'b0;
				skeleton_last_facing_right <= 1'b0;
        end
        else if (spawn_skeleton) begin
            skeleton_x <= spawn_x;
            skeleton_y <= spawn_y;
            move_counter <= 20'd0;
            moving <= 1'b0;
            facing_back <= 1'b0;
				skeleton_last_facing_right <= 1'b0;
        end
        else if (movement_enable && !shooting) begin
            if (move_counter == 20'd999999) begin
                move_counter <= 20'd0;
                if ((next_x != skeleton_x) || (next_y != skeleton_y)) begin
                    skeleton_x <= next_x;
                    skeleton_y <= next_y;
                    moving <= 1'b1;
                    if (next_x < skeleton_x) begin
                        skeleton_last_facing_right  <= 1'b0;
                        facing_back <= 1'b0;
                    end
                    else if (next_x > skeleton_x) begin
                        skeleton_last_facing_right  <= 1'b1;
                        facing_back <= 1'b0;
                    end
                    else if (next_y < skeleton_y) begin
                        facing_back <= 1'b1;
                    end
                    else if (next_y > skeleton_y) begin
                        facing_back <= 1'b0;
                    end
                end
                else begin
                    moving <= 1'b0;
                end
            end
            else begin
                move_counter <= move_counter + 1'b1;
            end
        end
        else if (movement_enable && !shooting) begin
            move_counter <= 20'd0;
            moving <= 1'b0;
        end
        else begin
            move_counter <= 20'd0;
            moving <= 1'b0;
        end
    end
	 wire aim_right;
    enemy_shooter SHOOTER (
        .clk(CLOCK_50),
        .reset_n(reset_n),
        .enable(movement_enable),
        .spawn(spawn_skeleton),
        .target_valid(player_visible),
        .laser_ready(laser_ready),
        .enemy_x(skeleton_x),
        .enemy_y(skeleton_y),
        .target_x(player_x),
        .target_y(player_y),
        .enemy_width(8'd10),
        .enemy_height(8'd30),
        .detection_range(10'd144),
        .allow_diagonal(ALLOW_DIAGONAL),
        .fire_allowed(1'b1),
        .first_shot_delay(FIRST_SHOT_DELAY),
        .cooldown(SHOT_COOLDOWN),
        .fire(fire),
        .shot_x(shot_x),
        .shot_y(shot_y),
        .shot_dir(shot_dir),
        .shooting(shooting),
        .aim_right(aim_right)
    );
    assign facing_right = shooting ? aim_right : skeleton_last_facing_right;
endmodule
