module robot(
	// Timing Behaviors
	input CLOCK_50,
	input reset_n,
	// Player screen coordinates
	output reg [9:0] robot_x,
	output reg [9:0] robot_y,
	// Collision
	input wire movement_allowed,
	output reg [9:0] next_x,
	output reg [9:0] next_y,
	// Spawning
	input wire spawn_robot,
	input wire robot_enable,
	input wire [9:0] spawn_x,
	input wire [9:0] spawn_y,
	// Moving
	output wire moving,
	output wire facing_right,
	output wire shooting,
	// Shooting (target and laser request)
	input wire [9:0] player_x,
	input wire [9:0] player_y,
	input wire player_visible,
	input wire laser_ready,
	output wire fire,
	output wire [9:0] shot_x,
	output wire [9:0] shot_y,
	output wire [3:0] shot_dir
);
	// ------------------------------------------------------------
	// Fixed robot shooting configuration
	// ------------------------------------------------------------
	localparam [26:0] FIRST_SHOT_DELAY = 27'd100000000; // 2.0 s
	localparam [26:0] SHOT_COOLDOWN    = 27'd75000000;  // 1.5 s
	localparam ALLOW_DIAGONAL = 1'b1;
	// Direction Definitions
	localparam ROBOT_UP = 2'b00;
	localparam ROBOT_DOWN = 2'b01;
	localparam ROBOT_LEFT = 2'b10;
	localparam ROBOT_RIGHT = 2'b11;
	//Current Direction
	reg [1:0] direction;
	reg last_horizontal_right;
	// LFSR Random Direction Generator
	reg [3:0] random_state;
	wire [3:0] spawn_seed;
	assign spawn_seed = spawn_x[3:0] ^ spawn_x[7:4] ^ spawn_y[3:0] ^ spawn_y[7:4];
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n) begin
			// Initial Random Value
			random_state <= 4'b1011;
		end
		else if (spawn_robot) begin
			// Give each robot a different random starting sequence
			if (spawn_seed == 4'b0000)
				random_state <= 4'b1011;
			else
				random_state <= spawn_seed;
		end
		else begin
			// Shifts rand by using the bottom 2 digits and XOR to calculate a new set
			random_state <= {random_state[2:0], random_state[3] ^ random_state[2]};
		end
	end
	// Movement timer (Smooth Movement)
	reg [20:0] move_counter;
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n)
			move_counter <= 21'd0;
		else if (!robot_enable || spawn_robot)
			move_counter <= 21'd0;
		else if (move_counter == 21'd1333332)
			move_counter <= 21'd0;
		else
			move_counter <= move_counter + 1'b1;
	end
	// Direction Counter
	reg [4:0] direction_counter;
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if(!reset_n) begin
			// Initial position
			robot_x <= 10'd160;
			robot_y <= 10'd120;
			// Initial Direction
			direction <= ROBOT_RIGHT;
			last_horizontal_right <= 1'b1;
			// Direction Counter Reset
			direction_counter <= 5'd0;
		end
		else if (spawn_robot) begin
			robot_x <= spawn_x;
			robot_y <= spawn_y;
			direction <= ROBOT_RIGHT;
			direction <= spawn_seed[1:0];
			last_horizontal_right <= spawn_seed[0];
		end
		else if(robot_enable && !shooting && move_counter == 21'd1333332) begin
			if (direction == ROBOT_LEFT)
				last_horizontal_right <= 1'b0;
			else if (direction == ROBOT_RIGHT)
				last_horizontal_right <= 1'b1;
			if (movement_allowed) begin
				robot_x <= next_x;
				robot_y <= next_y;
			end
			else begin
				case (direction)
					ROBOT_UP, ROBOT_DOWN: begin
						if (random_state[0])
							direction <= ROBOT_LEFT;
						else
							direction <= ROBOT_RIGHT;
					end
					ROBOT_LEFT, ROBOT_RIGHT: begin
						if (random_state[0])
							direction <= ROBOT_UP;
						else
							direction <= ROBOT_DOWN;
					end
				endcase
			end
			if(direction_counter == 5'd24) begin
				// Resets direction counter
				direction_counter <= 5'd0;
				// New direction chooser
				case(random_state[1:0])
					2'b00: direction <= ROBOT_UP;
					2'b01: direction <= ROBOT_DOWN;
					2'b10: direction <= ROBOT_LEFT;
					2'b11: direction <= ROBOT_RIGHT;
				endcase
			end
			else
			direction_counter <= direction_counter + 1'b1;
		end
	end	
	// Calculate the robot's proposed next position
	always @(*) begin
		next_x = robot_x;
		next_y = robot_y;
		case(direction)
			ROBOT_UP:    next_y = robot_y - 10'd2;
			ROBOT_DOWN:  next_y = robot_y + 10'd2;
			ROBOT_LEFT:  next_x = robot_x - 10'd2;
			ROBOT_RIGHT: next_x = robot_x + 10'd2;
		endcase
	end
	assign moving = robot_enable && !shooting && movement_allowed;
	// ------------------------------------------------------------
	// Shooting: The robot stands still and faces the player 
	// while shooting
	// ------------------------------------------------------------
	wire aim_right;
	enemy_shooter SHOOTER (
		.clk(CLOCK_50),
		.reset_n(reset_n),
		.enable(robot_enable),
		.spawn(spawn_robot),
		.target_valid(player_visible),
		.laser_ready(laser_ready),
		.enemy_x(robot_x),
		.enemy_y(robot_y),
		.target_x(player_x),
		.target_y(player_y),
		.enemy_width(8'd12),
		.enemy_height(8'd24),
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
	assign facing_right = shooting ? aim_right : last_horizontal_right;
endmodule