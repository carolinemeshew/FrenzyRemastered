module maze_renderer(
	input [9:0] pixel_x,
	input [9:0] pixel_y,
	input display_active,
	input [3:0] cell_data,
	input [9:0] player_x,
	input [9:0] player_y,
	input [3:0] player_frame,
	input player_visible,
	input [17:0] robot_active,
	input [179:0] robot_x,
	input [179:0] robot_y,
	input [71:0] robot_frame,
	input wire [127:0] laser_active,
	input wire [127:0] laser_owner,
	input wire [1279:0] laser_x_pos,
	input wire [1279:0] laser_y_pos,
	output wire [4:0] read_row,
	output wire [4:0] read_col,
	output wire [7:0] VGA_R,
	output wire [7:0] VGA_G,
	output wire [7:0] VGA_B
);
	// ------------------------------------------------------------
	// Maze display parameters
	// ------------------------------------------------------------
	parameter MAZE_COLS = 4'd12,
				 MAZE_ROWS = 4'd12,
				 CELL_W = 6'd36,
				 CELL_H = 6'd36,
				 WALL_THICKNESS = 4'd5,
				 MAZE_START_X = 8'd104,
				 MAZE_START_Y = 6'd24,
				 MAZE_W = 10'd432,
				 MAZE_H = 10'd432;
	parameter EMPTY = 4'b0000,
				 WALL_H = 4'b0001,
				 WALL_V = 4'b0010,
				 EXIT = 4'b0011,
				 PLAYER_SPAWN = 4'b0100,
				 WALL_CROSS = 4'b0101,
				 WALL_H_MID = 4'b1010,
				 WALL_V_MID = 4'b1011,
				 WALL_H_END = 4'b0110,
				 WALL_V_END = 4'b0111,
				 EXIT_H_END = 4'b1000,
				 EXIT_V_END = 4'b1001;
	reg [4:0] maze_row;
	reg [4:0] maze_col;
	reg [5:0] local_x;
	reg [5:0] local_y;
	reg in_maze_pixel;
	reg h_line;
	reg v_line;
	reg [7:0] r;
	reg [7:0] g;
	reg [7:0] b;
	wire [8:0] sprite_addr;
	wire sprite_pixel;
	assign sprite_addr = ((pixel_y - player_y) * 9'd12) + (pixel_x - player_x);
	player_sprite_rom SPRITE_ROM(
		.frame_select(player_frame), 
		.pixel_addr(sprite_addr), 
		.sprite_pixel(sprite_pixel)
	);
	reg [4:0] robot_index;
	wire robot_sprite_pixel;
	wire [8:0] robot_sprite_addr;
	reg robot_in_bounds;
	wire [3:0] current_robot_frame;
	assign current_robot_frame = robot_frame[robot_index * 4 +: 4];
	robot_sprite_rom ROBOT_ROM(
		.frame_select(current_robot_frame), 
		.pixel_addr(robot_sprite_addr), 
		.sprite_pixel(robot_sprite_pixel)
	);
	// ------------------------------------------------------------
	// Determine whether the current pixel is inside the maze
	// ------------------------------------------------------------
	always @(*) begin
		if ((pixel_x >= MAZE_START_X) && (pixel_x < MAZE_START_X + MAZE_W) && (pixel_y >= MAZE_START_Y) && (pixel_y < MAZE_START_Y + MAZE_H))
			in_maze_pixel = 1'b1;
		else
			in_maze_pixel = 1'b0;
	end
	// ------------------------------------------------------------
	// Convert pixel coordinates into maze cell coordinates
	// ------------------------------------------------------------
	always @(*) begin
		if (in_maze_pixel) begin
			maze_col = (pixel_x - MAZE_START_X) / CELL_W;
			maze_row = (pixel_y - MAZE_START_Y) / CELL_H;
			local_x = (pixel_x - MAZE_START_X) % CELL_W;
			local_y = (pixel_y - MAZE_START_Y) % CELL_H;
		end
		else begin
			maze_col = 5'd0;
			maze_row = 5'd0;
			local_x = 6'd0;
			local_y = 6'd0;
		end
	end
	assign read_row = maze_row;
	assign read_col = maze_col;
	integer robot_i;
	reg [9:0] selected_robot_x;
	reg [9:0] selected_robot_y;
	always @(*) begin
		robot_index = 3'd0;
		robot_in_bounds = 1'b0;
		selected_robot_x = 10'd0;
		selected_robot_y = 10'd0;
		for (robot_i = 0; robot_i < 8; robot_i = robot_i + 1) begin // Temporarily reduced from 18 to 8
			if (robot_active[robot_i] && pixel_x >= robot_x[robot_i * 10 +: 10] && pixel_x < robot_x[robot_i * 10 +: 10] + 10'd12 &&
				pixel_y >= robot_y[robot_i * 10 +: 10] && pixel_y < robot_y[robot_i * 10 +: 10] + 10'd24) begin
				robot_index = robot_i;
				robot_in_bounds = 1'b1;
				selected_robot_x = robot_x[robot_i * 10 +: 10];
				selected_robot_y = robot_y[robot_i * 10 +: 10];
			end
		end
	end
	wire [9:0] robot_dx;
	wire [9:0] robot_dy;
	wire [13:0] robot_address_full;
	assign robot_dx = pixel_x - selected_robot_x;
	assign robot_dy = pixel_y - selected_robot_y;
	assign robot_address_full = (robot_dy * 14'd12) + robot_dx;
	assign robot_sprite_addr = robot_in_bounds ? robot_address_full[8:0] : 9'd0;
	// ------------------------------------------------------------
	// Wall line positions
	//
	// Every horizontal wall type uses exactly the same horizontal
	// strip. Every vertical wall type uses exactly the same
	// vertical strip. This keeps wall segments aligned and straight.
	//
	// The last maze row/column use the bottom/right edge so the
	// outside border is drawn on the actual outside boundary.
	// ------------------------------------------------------------
	always @(*) begin
		if (maze_row == MAZE_ROWS - 1)
			h_line = (local_y >= CELL_H - WALL_THICKNESS);
		else
			h_line = (local_y < WALL_THICKNESS);
		if (maze_col == MAZE_COLS - 1)
			v_line = (local_x >= CELL_W - WALL_THICKNESS);
		else
			v_line = (local_x < WALL_THICKNESS);
	end
	// ------------------------------------------------------------
	// Laser pixel detection
	// First 8 shots = player
	// Next 18 shots = enemies
	// Each laser is 4x4 pixels
	// ------------------------------------------------------------
	integer laser_i;
	reg laser_in_bounds;
	reg selected_laser_owner;
	reg [9:0] selected_laser_x;
	reg [9:0] selected_laser_y;
	always @(*) begin
		laser_in_bounds = 1'b0;
		selected_laser_owner = 1'b0;
		selected_laser_x = 10'd0;
		selected_laser_y = 10'd0;
			for (laser_i = 0; laser_i < 26; laser_i = laser_i + 1) begin
				if (laser_active[laser_i] && pixel_x >= laser_x_pos[laser_i * 10 +: 10] && pixel_x < laser_x_pos[laser_i * 10 +: 10] + 10'd4 &&
					 pixel_y >= laser_y_pos[laser_i * 10 +: 10] && pixel_y < laser_y_pos[laser_i * 10 +: 10] + 10'd4) begin
				laser_in_bounds = 1'b1;
				selected_laser_owner = laser_owner[laser_i];
				selected_laser_x = laser_x_pos[laser_i * 10 +: 10];
				selected_laser_y = laser_y_pos[laser_i * 10 +: 10];
			end
		end
	end
	// ------------------------------------------------------------
	// Pixel color generation
	// ------------------------------------------------------------
	always @(*) begin
		r = 8'd0;
		g = 8'd0;
		b = 8'd0;
		if (display_active && in_maze_pixel) begin
			case (cell_data)
				EMPTY: begin
					r = 8'd0;
					g = 8'd0;
					b = 8'd0;
				end
				WALL_H, WALL_H_MID, WALL_H_END: begin
					if (h_line) begin
						r = 8'd210;
						g = 8'd65;
						b = 8'd190;
					end
				end
				WALL_V, WALL_V_MID, WALL_V_END: begin
					if (v_line) begin
						r = 8'd210;
						g = 8'd65;
						b = 8'd190;
					end
				end
				WALL_CROSS: begin
					if (h_line || v_line) begin
						r = 8'd210;
						g = 8'd65;
						b = 8'd190;
					end
				end
				EXIT, EXIT_H_END, EXIT_V_END: begin
					r = 8'd0;
					g = 8'd0;
					b = 8'd0;
				end
				PLAYER_SPAWN: begin
					r = 8'd0;
					g = 8'd0;
					b = 8'd0;
				end
				default: begin
					r = 8'd0;
					g = 8'd0;
					b = 8'd0;
				end
			endcase
		end
		if (display_active && player_visible && pixel_x >= player_x && pixel_x < player_x + 10'd12 && pixel_y >= player_y && pixel_y < player_y + 10'd24 && sprite_pixel) begin
			r = 8'd0;
			g = 8'd255;
			b = 8'd0;
		end
		if (display_active && robot_in_bounds && robot_sprite_pixel) begin
			r = 8'd255;
			g = 8'd0;
			b = 8'd0;
		end
		// Player lasers = green, Enemy lasers = red
		if (display_active && laser_in_bounds) begin
			if (selected_laser_owner == 1'b0) begin
				r = 8'd0;
				g = 8'd255;
				b = 8'd0;
			end
			else begin
				r = 8'd255;
				g = 8'd0;
				b = 8'd0;
			end
		end
	end
	assign VGA_R = r;
	assign VGA_G = g;
	assign VGA_B = b;
endmodule
