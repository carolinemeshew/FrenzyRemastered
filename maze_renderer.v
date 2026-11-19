module maze_renderer(
input [9:0] pixel_x, 
input [9:0] pixel_y, 
input display_active, 
input [2:0] cell_data, 
output wire [4:0] read_row, 
output wire [4:0] read_col, 
output wire [7:0] VGA_R, 
output wire [7:0] VGA_G, 
output wire [7:0] VGA_B
);
// Draws maze, player, robots, and lasers
// Additional Features: Explosive death animations, special wall graphics

// Maze Portion
parameter MAZE_COLS = 6'd32,
			 MAZE_ROWS = 6'd20,
			 CELL_W = 5'd18,
			 CELL_H = 5'd16,
			 WALL_THICKNESS = 3'd5,
			 MAZE_START_X = 7'd32,
			 MAZE_START_Y = 7'd40,
			 MAZE_W = 10'd576,
			 MAZE_H = 10'd320;
parameter EMPTY = 3'b000,
          WALL_H = 3'b001,
          WALL_V = 3'b010,
          EXIT = 3'b011,
          PLAYER_SPAWN = 3'b100,
          WALL_CROSS = 3'b101;
			 
reg [4:0] maze_row;
reg [4:0] maze_col;
reg [4:0] local_x;
reg [3:0] local_y;
reg in_maze_pixel;
reg h_line;
reg v_line;
reg [7:0] r;
reg [7:0] g;
reg [7:0] b;

always @(*) begin
	if ((pixel_x >= MAZE_START_X) && (pixel_x < MAZE_START_X + MAZE_W) && 
		 (pixel_y >= MAZE_START_Y) && (pixel_y < MAZE_START_Y + MAZE_H))
		in_maze_pixel = 1'b1;
	else
		in_maze_pixel = 1'b0;
end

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
        local_x = 5'd0;
        local_y = 4'd0;
    end
end

assign read_row = maze_row;
assign read_col = maze_col;

// Walls are drawn on the top edge (horizontal) and left edge (vertical) of a cell.
// In the last column / last row the line is trimmed so the outer corners stay square.
always @(*) begin
	h_line = (local_y < WALL_THICKNESS) &&
				(local_x < ((maze_col == MAZE_COLS - 1) ? WALL_THICKNESS : CELL_W));
	v_line = (local_x < WALL_THICKNESS) &&
				(local_y < ((maze_row == MAZE_ROWS - 1) ? WALL_THICKNESS : CELL_H));
end

always @(*) begin
	if (!display_active || !in_maze_pixel) begin
		r = 8'd0;
		g = 8'd0;
		b = 8'd0;
	end
	else begin
		case (cell_data)
			EMPTY: begin
				r = 8'd0;
				g = 8'd0;
				b = 8'd0;
			end
			WALL_H: begin // Base game: Solid Walls
				if (h_line) begin
					  r = 8'd255;
					  g = 8'd0;
					  b = 8'd255;
            end
			   else begin
					  r = 8'd0;
					  g = 8'd0;
					  b = 8'd0;
				end
			 end
			WALL_V: begin // Base game: Solid Walls
				 if (v_line) begin
					  r = 8'd255;
					  g = 8'd0;
					  b = 8'd255;
				 end
				 else begin
					  r = 8'd0;
					  g = 8'd0;
					  b = 8'd0;
				 end
			end
			WALL_CROSS: begin // Base game: Solid Walls
				 if (h_line || v_line) begin
					  r = 8'd255;
					  g = 8'd0;
					  b = 8'd255;
				 end
				 else begin
					  r = 8'd0;
					  g = 8'd0;
					  b = 8'd0;
				 end
			end
			EXIT: begin
				r = 8'd0;
				g = 8'd0;
				b = 8'd0;
			end
			PLAYER_SPAWN: begin
				r = 8'd0;
				g = 8'd255;
				b = 8'd255;
			end
			default: begin
				r = 8'd0;
				g = 8'd0;
				b = 8'd0;
			end
		endcase
	end
end

assign VGA_R = r;
assign VGA_G = g;
assign VGA_B = b;
	
endmodule