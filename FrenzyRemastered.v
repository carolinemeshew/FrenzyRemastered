module FrenzyRemastered(
	input CLOCK_50,
	input [3:0] KEY,
	input [9:0] SW,
	// UART joystick connection
	input joystick_uart_rx,
	// VGA connections
	output [7:0] VGA_R,
	output [7:0] VGA_G,
	output [7:0] VGA_B,
	output VGA_HS,
	output VGA_VS,
	output VGA_BLANK_N,
	output VGA_SYNC_N,
	output VGA_CLK,
	output [9:0] LEDR
);		
	// ------------------------------------------------------------
	// External button
	// ------------------------------------------------------------
	wire fire_button;
	wire start_button;
	assign start_button = ~fire_button;
	assign LEDR = {9'b0, fire_button};
	// ------------------------------------------------------------
	// VGA timing
	// ------------------------------------------------------------
	wire [9:0] pixel_x;
	wire [9:0] pixel_y;
	wire display_active;
	// ------------------------------------------------------------
	// UART joystick connections
	// ------------------------------------------------------------
	wire [9:0] joystick_x_uart;
	wire [9:0] joystick_y_uart;
	wire joystick_valid;
	wire [11:0] debug_joystick_x;
	wire [11:0] debug_joystick_y;
	// ------------------------------------------------------------
	// Maze connections
	// ------------------------------------------------------------
	wire [4:0] read_row;
	wire [4:0] read_col;
	wire [3:0] cell_data;
	wire generation_complete;
	wire [575:0] collision_map;
	wire [9:0] spawn_x;
	wire [9:0] spawn_y;
	wire exit_reached;
	reg new_room;
	reg spawn_player;
	reg room_movement_enable;
	// ------------------------------------------------------------
	// Player connections
	// ------------------------------------------------------------
	wire [9:0] player_x;
	wire [9:0] player_y;
	wire [9:0] next_x;
	wire [9:0] next_y;
	wire moving;
	wire facing_right;
	wire [3:0] player_frame;
	wire player_visible;
	wire player_movement_enable;
	wire player_x_movement_allowed;
	wire player_y_movement_allowed;
	// ------------------------------------------------------------
	// Game control connections
	// ------------------------------------------------------------
	wire game_start;
	wire game_active;
	wire respawn_request;
	reg respawn_complete;
	wire [1:0] lives;
	wire [1:0] screen_state;
	wire fire;
	wire player_died;
	wire new_game_reset;
	wire game_reset_n;
	assign game_reset_n = KEY[0] && !new_game_reset;
	// ------------------------------------------------------------
	// Enemy connections: up to 18 
	// ------------------------------------------------------------
	wire [17:0] enemy_active;
	wire [179:0] enemy_x;
	wire [179:0] enemy_y;
	wire [179:0] enemy_next_x;
	wire [179:0] enemy_next_y;
	wire [143:0] enemy_width;
	wire [143:0] enemy_height;
	wire [17:0] enemy_movement_allowed;
	wire [17:0] enemy_defeated_vector;
	// Enemy spawning
	wire [17:0] enemy_spawn;
	wire [179:0] enemy_spawn_x;
	wire [179:0] enemy_spawn_y;
	wire [35:0] enemy_type;
	wire robots_ready;
	// Enenmy animation
	wire [71:0] enemy_frame;
	wire [17:0] enemy_moving;
	wire [17:0] enemy_facing_right;
	wire [17:0] enemy_shooting;
	// Enemy shooting (one dedicated laser slot per enemy)
	localparam PLAYER_LASERS = 8;
	wire [17:0] enemy_fire;
	wire [179:0] enemy_shot_x;
	wire [179:0] enemy_shot_y;
	wire [71:0] enemy_shot_dir;
	// ------------------------------------------------
	// ENEMY START DELAY
	// ------------------------------------------------
	reg [26:0] enemy_delay_counter;
	reg enemy_delay_active;
	reg robots_ready_d;
	wire robots_ready_rise = robots_ready && !robots_ready_d;
	localparam [26:0] ENEMY_START_DELAY = 27'd24999999;
	// ------------------------------------------------------------
	// Laser connections
	// Shooter 0 = Player
	// Shooters 1-18 = Enemies
	// ------------------------------------------------------------
	wire [127:0] laser_active;
	wire [127:0] laser_owner;
	wire [127:0] laser_kill;
	wire [1279:0] laser_x_pos;
	wire [1279:0] laser_y_pos;
	wire [18:0] shooter_fire;
	wire [189:0] shooter_start_x;
	wire [189:0] shooter_start_y;
	wire [75:0] shooter_direction;
	// ------------------------------------------------------------
	// Room progression
	// ------------------------------------------------------------
	localparam WAIT_START       = 3'd0;
	localparam WAIT_GEN_LOW     = 3'd1;
	localparam WAIT_GEN_HIGH    = 3'd2;
	localparam PLAYING          = 3'd3;
	localparam RESPAWN_GEN_LOW  = 3'd4;
	localparam RESPAWN_GEN_HIGH = 3'd5;
	reg [2:0] room_state;
	reg level_up;
	// ------------------------------------------------------------
	// Room progression and respawning
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge game_reset_n) begin
		if (!game_reset_n) begin
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			room_movement_enable <= 1'b0;
			respawn_complete <= 1'b0;
			room_state <= WAIT_START;
			level_up <= 1'b0;
		end
		else begin
			// Default pulse signals
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			respawn_complete <= 1'b0;
			level_up <= 1'b0;
			case (room_state)
				// -----------------------------------------------
				// Wait for the Start Game button
				// -----------------------------------------------
				WAIT_START: begin
					room_movement_enable <= 1'b0;
					if (game_start) begin
						new_room <= 1'b1;
						room_state <= WAIT_GEN_LOW;
					end
				end
				// -----------------------------------------------
				// Initial maze generation
				// -----------------------------------------------
				WAIT_GEN_LOW: begin
					room_movement_enable <= 1'b0;
					if (!generation_complete)
						room_state <= WAIT_GEN_HIGH;
				end
				WAIT_GEN_HIGH: begin
					if (generation_complete && robots_ready) begin
						spawn_player <= 1'b1;
						room_movement_enable <= 1'b1;
						room_state <= PLAYING;
					end
				end
				// -----------------------------------------------
				// Active gameplay
				// -----------------------------------------------
				PLAYING: begin
					if (game_start) begin
						room_movement_enable <= 1'b0;
						new_room <= 1'b1;
						room_state <= WAIT_GEN_LOW;
					end
					else if (respawn_request) begin
						room_movement_enable <= 1'b0;
						new_room <= 1'b1;
						room_state <= RESPAWN_GEN_LOW;
					end
					else if (exit_reached) begin
						room_movement_enable <= 1'b0;
						level_up <= 1'b1;
						new_room <= 1'b1;
						room_state <= WAIT_GEN_LOW;
					end
				end
				// -----------------------------------------------
				// Wait for death-respawn generation
				// -----------------------------------------------
				RESPAWN_GEN_LOW: begin
					room_movement_enable <= 1'b0;
					if (!generation_complete)
						room_state <= RESPAWN_GEN_HIGH;
					end
				RESPAWN_GEN_HIGH: begin
					if (generation_complete && robots_ready) begin
						spawn_player <= 1'b1;
						room_movement_enable <= 1'b1;
						respawn_complete <= 1'b1;
						room_state <= PLAYING;
					end
				end
				default: begin
					room_state <= WAIT_START;
					room_movement_enable <= 1'b0;
				end
			endcase
		end
	end
	// ------------------------------------------------------------
	// Player movement enable and visibility
	// ------------------------------------------------------------
	assign player_movement_enable = game_active && room_movement_enable;
	assign player_visible = game_active && room_movement_enable;
	// ------------------------------------------------------------
	// Player laser request
	// Shooter slot 0 belongs to the player.
	// Direction: 0 = right, 1 = left.
	// ------------------------------------------------------------
	// Shooters 1-18 are the enemies (from enemy_shooter inside each enemy).
	assign shooter_fire = {enemy_fire, fire};
	assign shooter_start_x = {enemy_shot_x, (player_x + 10'd6)};
	assign shooter_start_y = {enemy_shot_y, (player_y + 10'd12)};
	reg [3:0] player_shot_direction;
	always @(*) begin
		if (joystick_x_uart > 10'd700 && joystick_y_uart > 10'd700)
			player_shot_direction = 4'd6; // Down-right
		else if (joystick_x_uart > 10'd700 && joystick_y_uart < 10'd300)
			player_shot_direction = 4'd4; // Up-right
		else if (joystick_x_uart < 10'd300 && joystick_y_uart > 10'd700)
			player_shot_direction = 4'd7; // Down-left
		else if (joystick_x_uart < 10'd300 && joystick_y_uart < 10'd300)
			player_shot_direction = 4'd5; // Up-left
		else if (joystick_x_uart > 10'd700)
			player_shot_direction = 4'd0; // Right
		else if (joystick_x_uart < 10'd300)
			player_shot_direction = 4'd1; // Left
		else if (joystick_y_uart < 10'd300)
			player_shot_direction = 4'd2; // Up
		else if (joystick_y_uart > 10'd700)
			player_shot_direction = 4'd3; // Down
		else
			player_shot_direction = facing_right ? 4'd0 : 4'd1;
	end
	assign shooter_direction = {enemy_shot_dir, player_shot_direction};
	// ------------------------------------------------------------
	// Enemy Delay
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge game_reset_n) begin
		if (!game_reset_n) begin
			enemy_delay_counter <= 27'd0;
			enemy_delay_active <= 1'b1;
			robots_ready_d <= 1'b0;
		end
		else begin
			robots_ready_d <= robots_ready;
			// New game, completed respawn, or newly generated room
			if (game_start || respawn_complete || robots_ready_rise) begin
				enemy_delay_counter <= 27'd0;
				enemy_delay_active <= 1'b1;
			end
			else if (enemy_delay_active) begin
				if (enemy_delay_counter >= ENEMY_START_DELAY) begin
					enemy_delay_counter <= 27'd0;
					enemy_delay_active <= 1'b0;
				end
				else begin
					enemy_delay_counter <= enemy_delay_counter + 1'b1;
				end
			end
		end
	end
	// ------------------------------------------------------------
	// UART Joystick
	// ------------------------------------------------------------
	joystick_uart JOYSTICK(
		.CLOCK_50(CLOCK_50), 
		.reset_n(KEY[0]),
		.uart_rx(joystick_uart_rx), 
		.joystick_x(joystick_x_uart), 
		.joystick_y(joystick_y_uart), 
		.joystick_valid(joystick_valid),
		.fire_button(fire_button)
	);
	// ------------------------------------------------------------
	// VGA controller
	// ------------------------------------------------------------
	vga_controller VGA(
		.clk(CLOCK_50), 
		.rst(KEY[0]), 
		.pixel_x(pixel_x), 
		.pixel_y(pixel_y), 
		.display_active(display_active), 
		.VGA_HS(VGA_HS), 
		.VGA_VS(VGA_VS), 
		.VGA_BLANK_N(VGA_BLANK_N), 
		.VGA_SYNC_N(VGA_SYNC_N), 
		.VGA_CLK(VGA_CLK)
	);
	// ------------------------------------------------------------
	// Game controls
	// ------------------------------------------------------------
	game_controls CONTROLS(
		.clk(CLOCK_50), 
		.rst(KEY[0]), 
		.start_button(start_button), 
		.player_died(player_died), 
		.respawn_complete(respawn_complete), 
		.game_start(game_start), 
		.game_active(game_active), 
		.respawn_request(respawn_request), 
		.fire(fire), .lives(lives), 
		.screen_state(screen_state),
		.new_game_reset(new_game_reset)
	);
	// ------------------------------------------------------------
	// Maze generator
	// ------------------------------------------------------------
	maze MAZE(
		.clk(CLOCK_50), 
		.rst(game_reset_n), 
		.new_room(new_room), 
		.read_row(read_row), 
		.read_col(read_col), 
		.cell_data(cell_data), 
		.generation_complete(generation_complete), 
		.spawn_x(spawn_x), 
		.spawn_y(spawn_y), 
		.collision_map(collision_map)
	);
	// ------------------------------------------------------------
	// Enemy spawner
	// ------------------------------------------------------------
	enemy_spawner ENEMY_SPAWNER(
		.clk(CLOCK_50),
		.reset_n(game_reset_n),
		.generation_complete(generation_complete),
		.collision_map(collision_map),
		.spawn_x(spawn_x),
		.spawn_y(spawn_y),
		.enemy_x(enemy_x),
		.enemy_y(enemy_y),
		.enemy_defeated(enemy_defeated_vector),
		.enemy_active(enemy_active),
		.enemy_spawn(enemy_spawn),
		.enemy_spawn_x(enemy_spawn_x),
		.enemy_spawn_y(enemy_spawn_y),
		.enemy_type(enemy_type),
		.enemy_width(enemy_width),
		.enemy_height(enemy_height),
		.robots_ready(robots_ready)
	);
	// ------------------------------------------------------------
	// Robot pool: 18 independent robot instances
	// ------------------------------------------------------------
	genvar robot_i;
	generate
		for (robot_i = 0; robot_i < 18; robot_i = robot_i + 1) begin : ROBOT_POOL
			robot ROBOT_UNIT(
				.CLOCK_50(CLOCK_50),
				.reset_n(game_reset_n),
				.robot_x(enemy_x[robot_i * 10 +: 10]),
				.robot_y(enemy_y[robot_i * 10 +: 10]),
				.movement_allowed(enemy_movement_allowed[robot_i]),
				.next_x(enemy_next_x[robot_i * 10 +: 10]),
				.next_y(enemy_next_y[robot_i * 10 +: 10]),
				.spawn_robot(enemy_spawn[robot_i]),
				.robot_enable(enemy_active[robot_i] && game_active && room_movement_enable && !enemy_delay_active),
				.spawn_x(enemy_spawn_x[robot_i * 10 +: 10]),
				.spawn_y(enemy_spawn_y[robot_i * 10 +: 10]),
				.moving(enemy_moving[robot_i]),
				.facing_right(enemy_facing_right[robot_i]),
				.shooting(enemy_shooting[robot_i]),
				.player_x(player_x),
				.player_y(player_y),
				.player_visible(player_visible),
				.laser_ready(!laser_active[PLAYER_LASERS + robot_i]),
				.fire(enemy_fire[robot_i]),
				.shot_x(enemy_shot_x[robot_i * 10 +: 10]),
				.shot_y(enemy_shot_y[robot_i * 10 +: 10]),
				.shot_dir(enemy_shot_dir[robot_i * 4 +: 4])
			);
			robot_animation ROBOT_ANIMATION(
				.CLOCK_50(CLOCK_50),
				.reset_n(game_reset_n),
				.moving(enemy_moving[robot_i]),
				.facing_right(enemy_facing_right[robot_i]),
				.shooting(enemy_shooting[robot_i]),
				.frame_select(enemy_frame[robot_i * 4 +: 4])
			);
		end
	endgenerate
	// ------------------------------------------------------------
	// Collisions
	// ------------------------------------------------------------		  
	collision collision_inst (
		.CLOCK_50(CLOCK_50), 
		.reset_n(game_reset_n), 
		.maze_ready(generation_complete), 
		.collision_map(collision_map), 
		.player_x(player_x), 
		.player_y(player_y), 
		.player_next_x(next_x), 
		.player_next_y(next_y), 
		.enemy_active(enemy_active), 
		.enemy_x(enemy_x),
		.enemy_y(enemy_y), 
		.enemy_next_x(enemy_next_x), 
		.enemy_next_y(enemy_next_y), 
		.enemy_width(enemy_width),  
		.enemy_height(enemy_height),
		.laser_active(laser_active), 
		.laser_owner(laser_owner), 
		.laser_x_pos(laser_x_pos), 
		.laser_y_pos(laser_y_pos),
		.player_x_movement_allowed(player_x_movement_allowed), 
		.player_y_movement_allowed(player_y_movement_allowed),
		.enemy_movement_allowed(enemy_movement_allowed), 
		.exit_reached(exit_reached), 
		.player_died(player_died),
		.enemy_defeated(enemy_defeated_vector), 
		.laser_kill(laser_kill)
	);
	// ------------------------------------------------------------
	// Player
	// ------------------------------------------------------------
	player PLAYER(
		.CLOCK_50(CLOCK_50), 
		.reset_n(game_reset_n), 
		.spawn_player(spawn_player), 
		.movement_enable(player_movement_enable), 
		.spawn_x(spawn_x),
		.spawn_y(spawn_y), 
		.player_x_movement_allowed(player_x_movement_allowed), 
		.player_y_movement_allowed(player_y_movement_allowed),
		.joystick_x_uart(joystick_x_uart), 
		.joystick_y_uart(joystick_y_uart), 
		.joystick_valid(joystick_valid), 
		.player_x(player_x),
		.player_y(player_y), 
		.moving(moving), 
		.facing_right(facing_right), 
		.debug_joystick_x(debug_joystick_x), 
		.debug_joystick_y(debug_joystick_y),
		.next_x(next_x), 
		.next_y(next_y)
	);
	// ------------------------------------------------------------
	// Player animation
	// ------------------------------------------------------------
	player_animation ANIMATION(
		.CLOCK_50(CLOCK_50), 
		.reset_n(game_reset_n), 
		.moving(moving), 
		.facing_right(facing_right), 
		.shooting(1'b0), 
		.frame_select(player_frame)
	);
	laser_manager laser_manager_inst (
		.CLOCK_50(CLOCK_50),
		.reset_n(game_reset_n),
		.clear_all(new_room | !game_active),
		.shooter_fire(shooter_fire),
		.shooter_start_x(shooter_start_x),
		.shooter_start_y(shooter_start_y),
		.shooter_direction(shooter_direction),
		.laser_kill(laser_kill),
		.laser_active(laser_active),
		.laser_owner(laser_owner),
		.laser_x_pos(laser_x_pos),
		.laser_y_pos(laser_y_pos)
	);
	// ------------------------------------------------------------
	// Maze and player renderer
	// ------------------------------------------------------------
	wire [7:0] maze_R;
	wire [7:0] maze_G;
	wire [7:0] maze_B;
	maze_renderer RENDERER(
		.pixel_x(pixel_x),
		.pixel_y(pixel_y),
		.display_active(display_active),
		.cell_data(cell_data),
		.player_x(player_x),
		.player_y(player_y),
		.player_frame(player_frame),
		.player_visible(player_visible),
		.robot_active(enemy_active),
		.robot_x(enemy_x),
		.robot_y(enemy_y),
		.robot_frame(enemy_frame),
		.laser_active(laser_active),
		.laser_owner(laser_owner),
		.laser_x_pos(laser_x_pos),
		.laser_y_pos(laser_y_pos),
		.read_row(read_row),
		.read_col(read_col),
		.VGA_R(maze_R),
		.VGA_G(maze_G),
		.VGA_B(maze_B)
	);
	// ------------------------------------------------------------
	// Screen images
	// ------------------------------------------------------------
	wire [8:0] screen_x;
	wire [8:0] screen_y;
	wire [17:0] screen_pixel_addr;
	wire screen_in_bounds;
	assign screen_in_bounds = (pixel_x >= 10'd104 && pixel_x < 10'd536) && (pixel_y >= 10'd24  && pixel_y < 10'd456);
	wire [9:0] screen_x_full;
	wire [9:0] screen_y_full;
	assign screen_x_full = pixel_x - 10'd104;
	assign screen_y_full = pixel_y - 10'd24;
	assign screen_x = screen_x_full[8:0];
	assign screen_y = screen_y_full[8:0];
	assign screen_pixel_addr = (screen_y * 18'd432) + screen_x;
	// Delay screen selection to match synchronous ROM
	reg [1:0] screen_select_delayed;
	reg screen_pixel_active;
	reg screen_in_bounds_delayed;
	always @(posedge VGA_CLK or negedge KEY[0]) begin
		if (!KEY[0]) begin
			screen_select_delayed <= 2'd0;
			screen_pixel_active <= 1'b0;
			screen_in_bounds_delayed <= 1'b0;
		end
		else begin
			screen_select_delayed <= screen_state;
			screen_pixel_active <= display_active && (screen_state != 2'd3);
			screen_in_bounds_delayed <= screen_in_bounds;
		end
	end
	// Screen ROM
	wire [2:0] screen_pixel;
	game_screens_rom SCREENS(
		.clk(VGA_CLK), 
		.screen_select(screen_select_delayed), 
		.pixel_addr(screen_pixel_addr),
		.screen_pixel(screen_pixel)
	);
	// Convert 3-bit RGB into VGA colors
	wire [7:0] screen_R;
	wire [7:0] screen_G;
	wire [7:0] screen_B;
	assign screen_R = screen_pixel[2] ? 8'hFF : 8'h00;
	assign screen_G = screen_pixel[1] ? 8'hFF : 8'h00;
	assign screen_B = screen_pixel[0] ? 8'hFF : 8'h00;
	// ------------------------------------------------------------
	// Score and HUD
	// ------------------------------------------------------------
	wire hud_pixel_active;
	wire hud_pixel_active_from_score;
	assign hud_pixel_active = (game_active || (screen_state == 2'd2)) && hud_pixel_active_from_score;
	wire [7:0] hud_R;
	wire [7:0] hud_G;
	wire [7:0] hud_B;
	score SCORE(
		.clk(CLOCK_50), 
		.rst(KEY[0]), 
		.enemy_defeated(enemy_defeated_vector), 
		.level_up(level_up), 
		.pixel_x(pixel_x), 
		.pixel_y(pixel_y), 
		.lives(lives),
		.display_active(display_active && (game_active || (screen_state == 2'd2))), 
		.game_over_display(screen_state == 2'd2),
		.clear_score(new_game_reset),
		.pixel_active(hud_pixel_active_from_score), 
		.VGA_R(hud_R), 
		.VGA_G(hud_G), 
		.VGA_B(hud_B)
	);
	// ------------------------------------------------------------
	// Final VGA color selection
	// Screen images take priority over gameplay.
	// HUD takes priority over the maze during gameplay.
	// ------------------------------------------------------------
	assign VGA_R = hud_pixel_active ? hud_R : screen_pixel_active ? (screen_in_bounds_delayed ? screen_R : 8'd0) : maze_R;
	assign VGA_G = hud_pixel_active ? hud_G : screen_pixel_active ? (screen_in_bounds_delayed ? screen_G : 8'd0) : maze_G;
	assign VGA_B = hud_pixel_active ? hud_B : screen_pixel_active ? (screen_in_bounds_delayed ? screen_B : 8'd0) : maze_B;
endmodule

