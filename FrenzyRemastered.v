module FrenzyRemastered(
    input CLOCK_50,
    input [3:0] KEY,
    input [9:0] SW,
//    input start_button,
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
    output VGA_CLK
);


		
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
    wire [9:0] spawn_x;
    wire [9:0] spawn_y;
    wire exit_reached;
    reg new_room;
    reg spawn_player;
    reg room_movement_enable;
    // ------------------------------------------------------------
    // Player and Collision connections
    // ------------------------------------------------------------
    wire [9:0] player_x;
    wire [9:0] player_y;
    wire moving;
    wire facing_right;
    wire [3:0] player_frame;
    wire player_visible;
    wire player_movement_enable;
	 wire [9:0] next_x;
	 wire [9:0] next_y;
	 wire movement_allowed;
	 wire [575:0] collision_map;
    // ------------------------------------------------------------
    // Game control connections
    // ------------------------------------------------------------
    wire game_start;
    wire game_active;
    wire respawn_request;
    reg respawn_complete;
    wire [1:0] lives;
    wire [1:0] screen_state;
    // Temporary placeholders
    wire player_died = 1'b0;
    wire enemy_defeated = 1'b0;
    // ------------------------------------------------------------
    // Room progression
    // ------------------------------------------------------------
    localparam WAIT_START       = 3'd0;
    localparam WAIT_GEN_LOW     = 3'd1;
    localparam WAIT_GEN_HIGH    = 3'd2;
    localparam PLAYING          = 3'd3;
    localparam RESPAWN_GEN_LOW  = 3'd4;
    localparam RESPAWN_GEN_HIGH = 3'd5;
    localparam FINISHED         = 3'd6;
    reg [2:0] room_state;
    reg [1:0] room_number;
    reg level_up;
    // ------------------------------------------------------------
    // Room progression and respawning
    // ------------------------------------------------------------
    always @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) begin
            new_room <= 1'b0;
            spawn_player <= 1'b0;
            room_movement_enable <= 1'b0;
            respawn_complete <= 1'b0;
            room_number <= 2'd0;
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
                        room_number <= 2'd1;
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
                    if (generation_complete) begin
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
                        room_number <= 2'd1;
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
                        if (room_number < 2'd3) begin
                            room_number <= room_number + 1'b1;
                            level_up <= 1'b1;
                            new_room <= 1'b1;
                            room_state <= WAIT_GEN_LOW;
                        end
                        else begin
                            room_state <= FINISHED;
                        end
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
                    if (generation_complete) begin
                        spawn_player <= 1'b1;
                        room_movement_enable <= 1'b1;
                        respawn_complete <= 1'b1;
                        room_state <= PLAYING;
                    end
                end
                // -----------------------------------------------
                // Completed final room
                // -----------------------------------------------
                FINISHED: begin
                    room_movement_enable <= 1'b0;
                    if (game_start) begin
                        room_number <= 2'd1;
                        new_room <= 1'b1;
                        room_state <= WAIT_GEN_LOW;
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
    // Player movement enable
    // ------------------------------------------------------------
    assign player_movement_enable = game_active && room_movement_enable;
    assign player_visible = game_active && room_movement_enable;
	 // ------------------------------------------------------------
	 // UART Joystick
	 // ------------------------------------------------------------
	 joystick_uart JOYSTICK(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .uart_rx(joystick_uart_rx), .joystick_x(joystick_x_uart), 
									.joystick_y(joystick_y_uart), .joystick_valid(joystick_valid));
    // ------------------------------------------------------------
    // VGA controller
    // ------------------------------------------------------------
    vga_controller VGA(.clk(CLOCK_50), .rst(KEY[0]), .pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), 
							  .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK));
    // ------------------------------------------------------------
    // Game controls
    // ------------------------------------------------------------
    game_controls CONTROLS(.clk(CLOCK_50), .rst(KEY[0]), .start_button(~KEY[3]), .player_died(player_died), 
									.respawn_complete(respawn_complete), .game_start(game_start), .game_active(game_active), 
									.respawn_request(respawn_request), .fire(fire), .lives(lives), .screen_state(screen_state) );
    // ------------------------------------------------------------
    // Maze generator
    // ------------------------------------------------------------
    maze MAZE(.clk(CLOCK_50), .rst(KEY[0]), .new_room(new_room), .read_row(read_row), .read_col(read_col), .cell_data(cell_data), 
				  .generation_complete(generation_complete), .spawn_x(spawn_x), .spawn_y(spawn_y), .player_x(player_x), 
				  .player_y(player_y), .next_x(next_x), .next_y(next_y), .exit_reached(exit_reached), .movement_allowed(movement_allowed)
				  .collision_map(collision_map));
    // ------------------------------------------------------------
    // Player
    // ------------------------------------------------------------
    player PLAYER(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .spawn_player(spawn_player), .movement_enable(player_movement_enable), 
						.spawn_x(spawn_x), .spawn_y(spawn_y), .movement_allowed(movement_allowed), .joystick_x_uart(joystick_x_uart), 
						.joystick_y_uart(joystick_y_uart), .joystick_valid(joystick_valid), .player_x(player_x), .player_y(player_y), 
						.moving(moving), .facing_right(facing_right), .debug_joystick_x(debug_joystick_x), .debug_joystick_y(debug_joystick_y),
						.next_x(next_x), .next_y(next_y));
    // ------------------------------------------------------------
    // Player animation
    // ------------------------------------------------------------
    player_animation ANIMATION(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .moving(moving), .facing_right(facing_right), .shooting(1'b0),
										 .frame_select(player_frame));
    // ------------------------------------------------------------
    // Maze and player renderer
    // ------------------------------------------------------------
    wire [7:0] maze_R;
    wire [7:0] maze_G;
    wire [7:0] maze_B;
    maze_renderer RENDERER(.pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), .cell_data(cell_data), .player_x(player_x), 
									.player_y(player_y), .player_frame(player_frame), .player_visible(player_visible), .read_row(read_row), 
									.read_col(read_col), .VGA_R(maze_R), .VGA_G(maze_G), .VGA_B(maze_B));
    // ------------------------------------------------------------
    // Screen images
    // ------------------------------------------------------------
    wire [8:0] screen_x;
    wire [8:0] screen_y;
    wire [17:0] screen_pixel_addr;
    wire screen_in_bounds;
    assign screen_in_bounds = (pixel_x >= 10'd104 && pixel_x < 10'd536) && (pixel_y >= 10'd24  && pixel_y < 10'd456);
    // Convert VGA coordinates to screen image coordinates
    assign screen_x = pixel_x - 10'd104;
    assign screen_y = pixel_y - 10'd24;
    assign screen_pixel_addr = (screen_y * 18'd432) + screen_x;
    // Delay screen selection to match synchronous ROM
    reg [1:0] screen_select_delayed;
    reg screen_pixel_active;
    always @(posedge VGA_CLK or negedge KEY[0]) begin
        if (!KEY[0]) begin
            screen_select_delayed <= 2'd0;
            screen_pixel_active <= 1'b0;
        end
        else begin
            screen_select_delayed <= screen_state;
            screen_pixel_active <= display_active && (screen_state != 2'd3) && screen_in_bounds;
        end
    end
    // Screen ROM
    wire [2:0] screen_pixel;
    game_screens_rom SCREENS(.clk(VGA_CLK), .screen_select(screen_select_delayed), .pixel_addr(screen_pixel_addr),
									  .screen_pixel(screen_pixel));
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
    wire [7:0] hud_R;
    wire [7:0] hud_G;
    wire [7:0] hud_B;
    score SCORE(.clk(CLOCK_50), .rst(KEY[0]), .enemy_defeated(enemy_defeated), .level_up(level_up), .pixel_x(pixel_x), .pixel_y(pixel_y), 
					 .lives(lives), .display_active(display_active), .pixel_active(hud_pixel_active), .VGA_R(hud_R), .VGA_G(hud_G), .VGA_B(hud_B));
    // ------------------------------------------------------------
    // Final VGA color selection
    // Screen images take priority over gameplay.
    // HUD takes priority over the maze during gameplay.
    // ------------------------------------------------------------
    assign VGA_R = screen_pixel_active ? screen_R : hud_pixel_active ? hud_R : maze_R;
    assign VGA_G = screen_pixel_active ? screen_G : hud_pixel_active ? hud_G : maze_G;
    assign VGA_B = screen_pixel_active ? screen_B : hud_pixel_active ? hud_B : maze_B;
endmodule
