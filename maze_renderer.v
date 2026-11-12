module maze_renderer(
input [9:0] pixel_x, 
input [9:0] pixel_y, 
input display_active, 
input [1:0] cell_data, 
output wire [4:0] read_row, 
output wire [4:0] read_col, 
output wire [7:0] VGA_R, 
output wire [7:0] VGA_G, 
output wire [7:0] VGA_B);
// Draws maze, player, robots, and lasers
// Additional Features: Explosive death animations, special wall graphics

// Maze Portion
parameter MAZE_COLS = 6'd32,
			 MAZE_ROWS = 6'd20,
			 CELL_SIZE = 5'd16,
			 MAZE_START_X = 7'd64,
			 MAZE_START_Y = 7'd40,
			 MAZE_W = 10'd512,
			 MAZE_H = 10'd320;
parameter EMPTY = 2'b00,
			 WALL = 2'b01,
			 EXIT = 2'b10,
			 PLAYER_SPAWN = 2'b11;
			 
reg [4:0] maze_row;
reg [4:0] maze_col;
reg in_maze_pixel;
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
		maze_col = (pixel_x - MAZE_START_X) / CELL_SIZE;
		maze_row = (pixel_y - MAZE_START_Y) / CELL_SIZE;
	end
	else begin
		maze_col = 5'd0;
		maze_row = 5'd0;
	end
end

assign read_row = maze_row;
assign read_col = maze_col;

always @(*) begin
	if (!display_active || !in_maze_pixel) begin
		r = 8'd0;
		g = 8'd0;
		b = 8'd0;
	end
	else begin
		case (cell_data):
			EMPTY: begin
				r = 8'd0;
				g = 8'd0;
				b = 8'd0;
			end
			WALL: begin // Base game: Solid Walls
				r = 8'd255;
				g = 8'd0;
				b = 8'd255;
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