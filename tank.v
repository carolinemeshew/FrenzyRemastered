module tank(
    input CLOCK_50,
    input reset_n,
    input spawn_tank,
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
    output reg [9:0] tank_x,
    output reg [9:0] tank_y,
    output reg moving,
    output wire facing_right,
    output reg [9:0] next_x,
    output reg [9:0] next_y,
	  output wire retreating,
    output wire shooting,
    output wire fire,
    output wire [9:0] shot_x,
    output wire [9:0] shot_y,
    output wire [3:0] shot_dir
);
	 // ------------------------------------------------------------
    // Fixed tank shooting configuration
    // ------------------------------------------------------------
    localparam [26:0] FIRST_SHOT_DELAY = 27'd100000000; // 2.0 s
    localparam [26:0] SHOT_COOLDOWN    = 27'd75000000;  // 1.5 s
    localparam ALLOW_DIAGONAL = 1'b1;
    reg [29:0] move_counter;
    reg [9:0] horizontal_distance;
    reg [9:0] vertical_distance;
	 reg tank_last_facing_right;
    wire retreat;
    // ------------------------------------------------------------
	 // Tank movement and retreat configuration
	 // ------------------------------------------------------------
	 localparam [9:0] RETREAT_HORIZONTAL_RANGE = 10'd72;
	 localparam [9:0] RETREAT_VERTICAL_RANGE   = 10'd72;
	 // Calculate distance from player.
	 always @(*) begin
		  if (player_x >= tank_x)
			   horizontal_distance = player_x - tank_x;
		  else
			   horizontal_distance = tank_x - player_x;
		  if (player_y >= tank_y)
			   vertical_distance = player_y - tank_y;
		  else
			   vertical_distance = tank_y - player_y;
	 end

	 assign retreat = (horizontal_distance <= RETREAT_HORIZONTAL_RANGE) &&
	 					   (vertical_distance <= RETREAT_VERTICAL_RANGE);
	 assign retreating = retreat;
    // Determine tank movement.
    always @(*) begin
        next_x = tank_x;
        next_y = tank_y;
        if (retreat) begin
            // Move away vertically first.
            if ((player_y < tank_y) && move_down_allowed)
                next_y = tank_y + 10'd2;
            else if ((player_y > tank_y) && move_up_allowed)
                next_y = tank_y - 10'd2;
            // If vertical escape is unavailable, try horizontal escape.
            else if ((player_x < tank_x) && move_right_allowed)
                next_x = tank_x + 10'd2;
            else if ((player_x > tank_x) && move_left_allowed)
                next_x = tank_x - 10'd2;
            // If directly aligned, try any available escape direction.
            else if (move_down_allowed)
                next_y = tank_y + 10'd2;
            else if (move_up_allowed)
                next_y = tank_y - 10'd2;
            else if (move_left_allowed)
                next_x = tank_x - 10'd2;
            else if (move_right_allowed)
                next_x = tank_x + 10'd2;
        end
        else begin
            // Track player's horizontal position.
            if ((player_x < tank_x) && move_left_allowed)
                next_x = tank_x - 10'd2;
            else if ((player_x > tank_x) && move_right_allowed)
                next_x = tank_x + 10'd2;
            // If horizontal movement is blocked, try moving vertically
            // toward the player's row.
            else if ((player_y < tank_y) && move_up_allowed)
                next_y = tank_y - 10'd2;
            else if ((player_y > tank_y) && move_down_allowed)
                next_y = tank_y + 10'd2;
        end
    end
    // Movement timing and position.
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            tank_x <= 10'd0;
            tank_y <= 10'd0;
            move_counter <= 20'd0;
            moving <= 1'b0;
				tank_last_facing_right <= 1'b1;
        end
        else if (spawn_tank) begin
            tank_x <= spawn_x;
            tank_y <= spawn_y;
            move_counter <= 20'd0;
            moving <= 1'b0;
				tank_last_facing_right <= 1'b1;
        end
        else if (movement_enable  && !shooting) begin
            if (move_counter >= (retreating ? 21'd1249999 : 21'd1499999)) begin
                move_counter <= 21'd0;
                if ((next_x != tank_x) || (next_y != tank_y)) begin
                    tank_x <= next_x;
                    tank_y <= next_y;
                    moving <= 1'b1;
                    if (next_x > tank_x)
                        tank_last_facing_right <= 1'b1;
                    else if (next_x < tank_x)
                        tank_last_facing_right <= 1'b0;
                end
                else begin
                    moving <= 1'b0;
                end
            end
            else begin
                move_counter <= move_counter + 1'b1;
            end
        end
        else if (movement_enable && shooting) begin
            move_counter <= 21'd0;
            moving <= 1'b0;
        end
        else begin
            move_counter <= 21'd0;
            moving <= 1'b0;
        end
    end
	 wire aim_right;
    enemy_shooter SHOOTER (
        .clk(CLOCK_50),
        .reset_n(reset_n),
        .enable(movement_enable),
        .spawn(spawn_tank),
        .target_valid(player_visible),
        .laser_ready(laser_ready),
        .enemy_x(tank_x),
        .enemy_y(tank_y),
        .target_x(player_x),
        .target_y(player_y),
        .enemy_width(8'd24),
        .enemy_height(8'd18),
        .detection_range(10'd216),
        .allow_diagonal(ALLOW_DIAGONAL),
        .fire_allowed(!retreating),
        .first_shot_delay(FIRST_SHOT_DELAY),
        .cooldown(SHOT_COOLDOWN),
        .fire(fire),
        .shot_x(shot_x),
        .shot_y(shot_y),
        .shot_dir(shot_dir),
        .shooting(shooting),
        .aim_right(aim_right)
    );
    assign facing_right = shooting ? aim_right : tank_last_facing_right;
endmodule