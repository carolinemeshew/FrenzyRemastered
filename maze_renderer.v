module maze_renderer(
    input [9:0] pixel_x,
    input [9:0] pixel_y,
    input display_active,
    input [3:0] cell_data,
	 input [9:0] player_x,
 	 input [9:0] player_y,
	 input [3:0] player_frame,
	 input player_visible,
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
	 wire sprite_in_bounds;
	 wire [8:0] sprite_addr;
	 wire sprite_pixel;
	 assign sprite_in_bounds = (pixel_x >= player_x) && (pixel_x < player_x + 10'd12) && (pixel_y >= player_y) && (pixel_y < player_y + 10'd24);
	 assign sprite_addr = ((pixel_y - player_y) * 9'd12) + (pixel_x - player_x);
	 player_sprite_rom SPRITE_ROM(.frame_select(player_frame), .pixel_addr(sprite_addr), .sprite_pixel(sprite_pixel));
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
		 if (display_active && pixel_x >= player_x && pixel_x < player_x + 10'd12 && pixel_y >= player_y && pixel_y < player_y + 10'd24 && sprite_pixel) begin
			  r = 8'd0;
			  g = 8'd255;
			  b = 8'd0;
		 end
	 end
    assign VGA_R = r;
    assign VGA_G = g;
    assign VGA_B = b;
endmodule
