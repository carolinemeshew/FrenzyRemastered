module player(
	input CLOCK_50,
	input reset_n,
	input spawn_player,
	input movement_enable,
	input [9:0] spawn_x,
	input [9:0] spawn_y,
	input wire player_x_movement_allowed,
	input wire player_y_movement_allowed,
	input wire shooting,
	input wire [3:0] shot_dir,
	// UART connections
	input [9:0] joystick_x_uart,
	input [9:0] joystick_y_uart,
	input joystick_valid,
	// Player screen coordinates
	output reg [9:0] player_x,
	output reg [9:0] player_y,
	output reg moving,
	output reg facing_right,
	output wire [11:0] debug_joystick_x,
	output wire [11:0] debug_joystick_y,
	// Collision
	output reg [9:0] next_x,
	output reg [9:0] next_y 
);
	// ------------------------------------------------------------
	// Joystick readings
	// ------------------------------------------------------------
	reg [9:0] joystick_x;
	reg [9:0] joystick_y;
	assign debug_joystick_x = {2'b00, joystick_x};
	assign debug_joystick_y = {2'b00, joystick_y};
	// ------------------------------------------------------------
	// Joystick communication timeout
	// ------------------------------------------------------------
	localparam [22:0] JOYSTICK_TIMEOUT = 23'd5000000;
	reg [22:0] joystick_timeout_counter;
	reg joystick_connected;
	// ------------------------------------------------------------
	// UART joystick input
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n) begin
			joystick_x <= 10'd512;
			joystick_y <= 10'd512;
		end
		else if (joystick_valid) begin
			joystick_x <= joystick_x_uart;
			joystick_y <= joystick_y_uart;
		end
		else if (!joystick_connected) begin
			joystick_x <= 10'd512;
			joystick_y <= 10'd512;
		end
	end
	// ------------------------------------------------------------
	// Loss of Joystick UART Communication
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n) begin
			joystick_timeout_counter <= 23'd0;
			joystick_connected <= 1'b0;
		end
		else if (joystick_valid) begin
			joystick_timeout_counter <= 23'd0;
			joystick_connected <= 1'b1;
		end
		else if (joystick_timeout_counter < JOYSTICK_TIMEOUT) 
			joystick_timeout_counter <= joystick_timeout_counter + 1'b1;
		else 
			joystick_connected <= 1'b0;
	end
	// ------------------------------------------------------------
	// Joystick movement directions
	// ------------------------------------------------------------
	wire move_left;
	wire move_right;
	wire move_up;
	wire move_down;
	assign move_left  = (joystick_x < 10'd276);
	assign move_right = (joystick_x > 10'd445);
	assign move_up    = (joystick_y < 10'd276);
	assign move_down  = (joystick_y > 10'd445);
	// ------------------------------------------------------------
	// Movement timing
	// 50 MHz clock
	// 1,000,000 cycles = approximately 20 ms
	// Player moves 2 pixels per update
	// ------------------------------------------------------------
	reg [19:0] move_counter;
	// ------------------------------------------------------------
	// Next Position of Player
	// ------------------------------------------------------------
	always @(*) begin
		next_x = player_x;
		next_y = player_y;
		if (move_left)
			next_x = player_x - 10'd2;
		else if (move_right)
			next_x = player_x + 10'd2;
		if (move_up)
			next_y = player_y - 10'd2;
		else if (move_down)
			next_y = player_y + 10'd2;
	end
	// ------------------------------------------------------------
	// Player movement and facing direction
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n) begin
			player_x <= 10'd0;
			player_y <= 10'd0;
			move_counter <= 20'd0;
			moving <= 1'b0;
			facing_right <= 1'b1;
		end
		// Place player at the maze spawn location
		else if (spawn_player) begin
			player_x <= spawn_x;
			player_y <= spawn_y;
			move_counter <= 20'd0;
			moving <= 1'b0;
			facing_right <= 1'b1;
		end
		else begin
			// --------------------------------------------
			// FACING DIRECTION
			// --------------------------------------------
			if (shooting) begin
				if (shot_dir == 4'd1 || shot_dir == 4'd5 || shot_dir == 4'd7)
					facing_right <= 1'b0;
				else if (shot_dir == 4'd0 || shot_dir == 4'd4 || shot_dir == 4'd6)
					facing_right <= 1'b1;
				end
				else if (movement_enable && move_left && player_x_movement_allowed)
					facing_right <= 1'b0;
				else if (movement_enable && move_right && player_x_movement_allowed)
					facing_right <= 1'b1;
				// --------------------------------------------
				// PLAYER MOVEMENT
				// --------------------------------------------
				if (movement_enable) begin
					moving <= (move_left && player_x_movement_allowed) || (move_right && player_x_movement_allowed) ||
								 (move_up && player_y_movement_allowed) ||(move_down && player_y_movement_allowed);
					if (move_counter == 20'd999999) begin
						move_counter <= 20'd0;
					if (player_x_movement_allowed)
						player_x <= next_x;
					if (player_y_movement_allowed)
						player_y <= next_y;
				end
				else begin
					move_counter <= move_counter + 1'b1;
				end
			end
			else begin
				move_counter <= 20'd0;
				moving <= 1'b0;
			end
		end
	end
endmodule