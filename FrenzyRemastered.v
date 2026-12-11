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
	wire player_died_for_controls;
	wire new_game_reset;
	wire game_reset_n;
	assign game_reset_n = KEY[0] && !new_game_reset;
	// ------------------------------------------------------------
	// Enemy connections: up to 184
	// ------------------------------------------------------------
	wire [17:0] enemy_active;
	wire [179:0] enemy_x;
	wire [179:0] enemy_y;
	wire [179:0] enemy_next_x;
	wire [179:0] enemy_next_y;
	wire [143:0] enemy_width;
	wire [143:0] enemy_height;
	wire [17:0] robot_movement_allowed;
	wire [17:0] enemy_move_left_allowed;
	wire [17:0] enemy_move_right_allowed;
	wire [17:0] enemy_move_up_allowed;
	wire [17:0] enemy_move_down_allowed;
	wire [17:0] enemy_defeated_vector;
	// Enemy spawning
	wire [17:0] enemy_spawn;
	wire [179:0] enemy_spawn_x;
	wire [179:0] enemy_spawn_y;
	wire [35:0] enemy_type;
	wire enemies_ready;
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
	reg enemies_ready_d;
	wire enemies_ready_rise = enemies_ready && !enemies_ready_d;
	localparam [26:0] ENEMY_START_DELAY = 27'd24999999;
	// ------------------------------------------------------------
	// Laser connections
	// Shooter 0 = Player
	// Shooters 1-10 = Enemies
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
	wire [9:0] current_level;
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
	// Handshake back to game_controls: pulses when a respawn request is taken
	reg respawn_accepted;
	// Generation watchdog. Maze generation plus enemy placement takes well under
	// a millisecond; if a room has not finished after about one second the room
	// controller asks the maze for a fresh one instead of waiting forever.
	localparam [25:0] GEN_TIMEOUT = 26'd49999999;
	reg [25:0] gen_watchdog;
	// A death is only counted while the room is actually being played. Contact
	// or laser hits computed from stale positions while a room is regenerating
	// (or on the clock the player is teleported to the spawn point) must not
	// cost a life or start a respawn that nothing is listening for.
	assign player_died_for_controls = player_died && (room_state == PLAYING) && room_movement_enable && !spawn_player;
	// ------------------------------------------------------------
	// Room progression and respawning
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge game_reset_n) begin
		if (!game_reset_n) begin
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			room_movement_enable <= 1'b0;
			respawn_complete <= 1'b0;
			respawn_accepted <= 1'b0;
			room_state <= WAIT_START;
			level_up <= 1'b0;
			gen_watchdog <= 26'd0;
		end
		else begin
			// Default pulse signals
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			respawn_complete <= 1'b0;
			respawn_accepted <= 1'b0;
			level_up <= 1'b0;
			// Watchdog only runs while a room is being built
			if (room_state == WAIT_GEN_LOW || room_state == WAIT_GEN_HIGH ||
			    room_state == RESPAWN_GEN_LOW || room_state == RESPAWN_GEN_HIGH)
				gen_watchdog <= gen_watchdog + 1'b1;
			else
				gen_watchdog <= 26'd0;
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
					else if (gen_watchdog == GEN_TIMEOUT) begin
						new_room <= 1'b1;
						gen_watchdog <= 26'd0;
					end
				end
				WAIT_GEN_HIGH: begin
					if (generation_complete && enemies_ready) begin
						spawn_player <= 1'b1;
						room_movement_enable <= 1'b1;
						room_state <= PLAYING;
					end
					else if (gen_watchdog == GEN_TIMEOUT) begin
						new_room <= 1'b1;
						gen_watchdog <= 26'd0;
						room_state <= WAIT_GEN_LOW;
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
						respawn_accepted <= 1'b1;
						new_room <= 1'b1;
						room_state <= RESPAWN_GEN_LOW;
					end
					// spawn_player is high during the first PLAYING clock. The
					// player is still at its OLD position on that clock, and
					// exit_reached is computed from that old position against
					// the NEW maze, so it can fire on the very first clock and
					// skip straight into another room. Ignore it for that clock.
					else if (exit_reached && !spawn_player) begin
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
					else if (gen_watchdog == GEN_TIMEOUT) begin
						new_room <= 1'b1;
						gen_watchdog <= 26'd0;
					end
				end
				RESPAWN_GEN_HIGH: begin
					if (generation_complete && enemies_ready) begin
						spawn_player <= 1'b1;
						room_movement_enable <= 1'b1;
						respawn_complete <= 1'b1;
						room_state <= PLAYING;
					end
					else if (gen_watchdog == GEN_TIMEOUT) begin
						new_room <= 1'b1;
						gen_watchdog <= 26'd0;
						room_state <= RESPAWN_GEN_LOW;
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
	// Shooters 1-10 are the enemies, shooters 11-18 are empty (from enemy_shooter inside each enemy).
	assign shooter_fire = {enemy_fire, fire};
	assign shooter_start_x = {enemy_shot_x, (player_x + 10'd6)};
	assign shooter_start_y = {enemy_shot_y, (player_y + 10'd12)};
	// ------------------------------------------------------------
	// Player laser direction
	// Direction: 0 = right, 1 = left, 2 = up, 3 = down,
	//            4 = up-right, 5 = up-left,
	//            6 = down-right, 7 = down-left.
	// ------------------------------------------------------------
	reg [3:0] player_shot_direction;
	always @(*) begin
			  if (joystick_x_uart > 10'd700 && joystick_y_uart > 10'd700)
					player_shot_direction = 4'd6; // Down-Right
			  else if (joystick_x_uart > 10'd700 && joystick_y_uart < 10'd300)
					player_shot_direction = 4'd4; // Up-Right
			  else if (joystick_x_uart < 10'd300 && joystick_y_uart > 10'd700)
					player_shot_direction = 4'd7; // Down-Left
			  else if (joystick_x_uart < 10'd300 && joystick_y_uart < 10'd300)
					player_shot_direction = 4'd5; // Up-Left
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
			enemies_ready_d <= 1'b0;
		end
		else begin
			enemies_ready_d <= enemies_ready;
			// New game, completed respawn, or newly generated room
			if (game_start || respawn_complete || enemies_ready_rise) begin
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
		.player_died(player_died_for_controls), 
		.respawn_complete(respawn_complete), 
		.respawn_accepted(respawn_accepted),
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
		.level(current_level),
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
		.enemies_ready(enemies_ready)
	);
	// ------------------------------------------------------------
	// Enemy pool: 10 independent enemy instances
	// Each slot supports robots, skeletons, and tanks
	// ------------------------------------------------------------
	genvar enemy_i;
	generate
		 for (enemy_i = 0; enemy_i < 10; enemy_i = enemy_i + 1) begin : ENEMY_POOL
			  localparam [1:0] ROBOT_TYPE = 2'b00;
			  localparam [1:0] SKELETON_TYPE = 2'b01;
			  localparam [1:0] TANK_TYPE = 2'b10;
			  // Identify the enemy type assigned to this slot
			  wire is_robot;
			  wire is_skeleton;
			  wire is_tank;
			  assign is_robot = (enemy_type[enemy_i * 2 +: 2] == ROBOT_TYPE);
			  assign is_skeleton = (enemy_type[enemy_i * 2 +: 2] == SKELETON_TYPE);
			  assign is_tank = (enemy_type[enemy_i * 2 +: 2] == TANK_TYPE);
			  // ---------------------------------------------------
			  // Individual enemy controller connections
			  // ----------------------------------------------------
			  // Robot
			  wire [9:0] robot_x_i;
			  wire [9:0] robot_y_i;
			  wire [9:0] robot_next_x_i;
			  wire [9:0] robot_next_y_i;
			  wire robot_moving_i;
			  wire robot_facing_right_i;
			  wire robot_shooting_i;
			  wire robot_fire_i;
			  wire [9:0] robot_shot_x_i;
			  wire [9:0] robot_shot_y_i;
			  wire [3:0] robot_shot_dir_i;
			  wire [3:0] robot_frame_i;
			  robot ROBOT_UNIT(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.robot_x(robot_x_i),
					.robot_y(robot_y_i),
					.movement_allowed(robot_movement_allowed[enemy_i]),
					.next_x(robot_next_x_i),
					.next_y(robot_next_y_i),
					.spawn_robot(enemy_spawn[enemy_i] && is_robot),
					.robot_enable(enemy_active[enemy_i] && is_robot && game_active && room_movement_enable && !enemy_delay_active),
					.spawn_x(enemy_spawn_x[enemy_i * 10 +: 10]),
					.spawn_y(enemy_spawn_y[enemy_i * 10 +: 10]),
					.moving(robot_moving_i),
					.facing_right(robot_facing_right_i),
					.shooting(robot_shooting_i),
					.player_x(player_x),
					.player_y(player_y),
					.player_visible(player_visible),
					.laser_ready(!laser_active[PLAYER_LASERS + enemy_i]),
					.fire(robot_fire_i),
					.shot_x(robot_shot_x_i),
					.shot_y(robot_shot_y_i),
					.shot_dir(robot_shot_dir_i)
			  );
			  robot_animation ROBOT_ANIMATION(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.moving(robot_moving_i),
					.facing_right(robot_facing_right_i),
					.shooting(robot_shooting_i),
					.frame_select(robot_frame_i)
			  );
			  // Skeleton
			  wire [9:0] skeleton_x_i;
			  wire [9:0] skeleton_y_i;
			  wire [9:0] skeleton_next_x_i;
			  wire [9:0] skeleton_next_y_i;
			  wire skeleton_moving_i;
			  wire skeleton_facing_right_i;
			  wire skeleton_facing_back_i;
			  wire skeleton_shooting_i;
			  wire skeleton_fire_i;
			  wire [9:0] skeleton_shot_x_i;
			  wire [9:0] skeleton_shot_y_i;
			  wire [3:0] skeleton_shot_dir_i;
			  wire [3:0] skeleton_frame_i;
			  skeleton SKELETON_UNIT(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.spawn_skeleton(enemy_spawn[enemy_i] && is_skeleton),
					.movement_enable(enemy_active[enemy_i] && is_skeleton && game_active && room_movement_enable && !enemy_delay_active),
					.spawn_x(enemy_spawn_x[enemy_i * 10 +: 10]),
					.spawn_y(enemy_spawn_y[enemy_i * 10 +: 10]),
					.player_x(player_x),
					.player_y(player_y),
					.move_left_allowed(enemy_move_left_allowed[enemy_i]),
					.move_right_allowed(enemy_move_right_allowed[enemy_i]),
					.move_up_allowed(enemy_move_up_allowed[enemy_i]),
					.move_down_allowed(enemy_move_down_allowed[enemy_i]),
					.player_visible(player_visible),
					.laser_ready(!laser_active[PLAYER_LASERS + enemy_i]),
					.skeleton_x(skeleton_x_i),
					.skeleton_y(skeleton_y_i),
					.moving(skeleton_moving_i),
					.facing_right(skeleton_facing_right_i),
					.facing_back(skeleton_facing_back_i),
					.next_x(skeleton_next_x_i),
					.next_y(skeleton_next_y_i),
					.shooting(skeleton_shooting_i),
					.fire(skeleton_fire_i),
					.shot_x(skeleton_shot_x_i),
					.shot_y(skeleton_shot_y_i),
					.shot_dir(skeleton_shot_dir_i)
			  );
			  skeleton_animation SKELETON_ANIMATION(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.moving(skeleton_moving_i),
					.facing_right(skeleton_facing_right_i),
					.facing_back(skeleton_facing_back_i),
					.frame_select(skeleton_frame_i)
			  );
			  // Tank
			  wire [9:0] tank_x_i;
			  wire [9:0] tank_y_i;
			  wire [9:0] tank_next_x_i;
			  wire [9:0] tank_next_y_i;
			  wire tank_moving_i;
			  wire tank_facing_right_i;
			  wire tank_retreating_i;
			  wire tank_shooting_i;
			  wire tank_fire_i;
			  wire [9:0] tank_shot_x_i;
			  wire [9:0] tank_shot_y_i;
			  wire [3:0] tank_shot_dir_i;
			  wire [3:0] tank_frame_i;
			  tank TANK_UNIT(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.spawn_tank(enemy_spawn[enemy_i] && is_tank),
					.movement_enable(enemy_active[enemy_i] && is_tank && game_active && room_movement_enable && !enemy_delay_active),
					.spawn_x(enemy_spawn_x[enemy_i * 10 +: 10]),
					.spawn_y(enemy_spawn_y[enemy_i * 10 +: 10]),
					.player_x(player_x),
					.player_y(player_y),
					.move_left_allowed(enemy_move_left_allowed[enemy_i]),
					.move_right_allowed(enemy_move_right_allowed[enemy_i]),
					.move_up_allowed(enemy_move_up_allowed[enemy_i]),
					.move_down_allowed(enemy_move_down_allowed[enemy_i]),
					.player_visible(player_visible),
					.laser_ready(!laser_active[PLAYER_LASERS + enemy_i]),
					.tank_x(tank_x_i),
					.tank_y(tank_y_i),
					.moving(tank_moving_i),
					.facing_right(tank_facing_right_i),
					.next_x(tank_next_x_i),
					.next_y(tank_next_y_i),
					.retreating(tank_retreating_i),
					.shooting(tank_shooting_i),
					.fire(tank_fire_i),
					.shot_x(tank_shot_x_i),
					.shot_y(tank_shot_y_i),
					.shot_dir(tank_shot_dir_i)
			  );
			  tank_animation TANK_ANIMATION(
					.CLOCK_50(CLOCK_50),
					.reset_n(game_reset_n),
					.moving(tank_moving_i),
					.facing_right(tank_facing_right_i),
					.frame_select(tank_frame_i)
			  );
			  // ----------------------------------------------------
			  // Select the active enemy controller's outputs
			  // ----------------------------------------------------
			  assign enemy_x[enemy_i * 10 +: 10] = is_robot ? robot_x_i : is_skeleton ? skeleton_x_i : tank_x_i;
			  assign enemy_y[enemy_i * 10 +: 10] = is_robot ? robot_y_i : is_skeleton ? skeleton_y_i : tank_y_i;
			  assign enemy_next_x[enemy_i * 10 +: 10] = is_robot ? robot_next_x_i : is_skeleton ? skeleton_next_x_i : tank_next_x_i;
			  assign enemy_next_y[enemy_i * 10 +: 10] = is_robot ? robot_next_y_i : is_skeleton ? skeleton_next_y_i : tank_next_y_i;
			  assign enemy_moving[enemy_i] = is_robot ? robot_moving_i : is_skeleton ? skeleton_moving_i : tank_moving_i;
			  assign enemy_facing_right[enemy_i] = is_robot ? robot_facing_right_i : is_skeleton ? skeleton_facing_right_i : tank_facing_right_i;
			  assign enemy_shooting[enemy_i] = is_robot ? robot_shooting_i : is_skeleton ? skeleton_shooting_i : tank_shooting_i;
			  assign enemy_frame[enemy_i * 4 +: 4] = is_robot ? robot_frame_i : is_skeleton ? skeleton_frame_i : tank_frame_i;
			  assign enemy_fire[enemy_i] = is_robot ? robot_fire_i : is_skeleton ? skeleton_fire_i : tank_fire_i;
			  assign enemy_shot_x[enemy_i * 10 +: 10] = is_robot ? robot_shot_x_i : is_skeleton ? skeleton_shot_x_i : tank_shot_x_i;
			  assign enemy_shot_y[enemy_i * 10 +: 10] = is_robot ? robot_shot_y_i : is_skeleton ? skeleton_shot_y_i : tank_shot_y_i;
			  assign enemy_shot_dir[enemy_i * 4 +: 4] = is_robot ? robot_shot_dir_i : is_skeleton ? skeleton_shot_dir_i : tank_shot_dir_i;
		 end
	endgenerate
	// ------------------------------------------------------------
	// Unused enemy slots (10-17)
	// ------------------------------------------------------------
	assign enemy_x[179:100] = 80'd0;
	assign enemy_y[179:100] = 80'd0;
	assign enemy_next_x[179:100] = 80'd0;
	assign enemy_next_y[179:100] = 80'd0;
	assign enemy_frame[71:40] = 32'd0;
	assign enemy_moving[17:10] = 8'd0;
	assign enemy_facing_right[17:10] = 8'd0;
	assign enemy_shooting[17:10] = 8'd0;
	assign enemy_fire[17:10] = 8'd0;
	assign enemy_shot_x[179:100] = 80'd0;
	assign enemy_shot_y[179:100] = 80'd0;
	assign enemy_shot_dir[71:40] = 32'd0;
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
		.robot_movement_allowed(robot_movement_allowed), 
		.enemy_move_left_allowed(enemy_move_left_allowed),
		.enemy_move_right_allowed(enemy_move_right_allowed),
		.enemy_move_up_allowed(enemy_move_up_allowed),
		.enemy_move_down_allowed(enemy_move_down_allowed),
		.exit_reached(exit_reached), 
		.player_died(player_died),
		.enemy_defeated(enemy_defeated_vector), 
		.laser_kill(laser_kill)
	);
	// ------------------------------------------------------------
	// Player
	// ------------------------------------------------------------
	wire player_animation_shooting;
	assign player_animation_shooting = fire;
	player PLAYER(
		.CLOCK_50(CLOCK_50), 
		.reset_n(game_reset_n), 
		.spawn_player(spawn_player), 
		.movement_enable(player_movement_enable), 
		.spawn_x(spawn_x),
		.spawn_y(spawn_y), 
		.player_x_movement_allowed(player_x_movement_allowed), 
		.player_y_movement_allowed(player_y_movement_allowed),
		.shooting(player_animation_shooting),
		.shot_dir(player_shot_direction),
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
		.shooting(fire), 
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
		.enemy_active(enemy_active),
		.enemy_x(enemy_x),
		.enemy_y(enemy_y),
		.enemy_frame(enemy_frame),
		.enemy_type(enemy_type),
		.enemy_width(enemy_width),
		.enemy_height(enemy_height),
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
		.level(current_level),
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

