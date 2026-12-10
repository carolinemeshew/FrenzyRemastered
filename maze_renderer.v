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
	input [35:0] enemy_type,
   input [143:0] enemy_width,
   input [143:0] enemy_height,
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
	localparam ROBOT = 2'b00;
   localparam SKELETON = 2'b01;
   localparam TANK = 2'b10;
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
	// ------------------------------------------------------------
   // Player sprite ROM
   // ------------------------------------------------------------
	wire [8:0] sprite_addr;
	wire sprite_pixel;
	assign sprite_addr = ((pixel_y - player_y) * 9'd12) + (pixel_x - player_x);
	player_sprite_rom SPRITE_ROM(
		.frame_select(player_frame), 
		.pixel_addr(sprite_addr), 
		.sprite_pixel(sprite_pixel)
	);
	// ------------------------------------------------------------
   // Enemy sprite selection
   // ------------------------------------------------------------
   reg [4:0] enemy_index;
   reg enemy_in_bounds;
   reg [9:0] selected_enemy_x;
   reg [9:0] selected_enemy_y;
   reg [7:0] selected_enemy_width;
   reg [7:0] selected_enemy_height;
   wire [1:0] current_enemy_type;
   wire [3:0] current_enemy_frame;
   assign current_enemy_type = enemy_type[enemy_index * 2 +: 2];
   assign current_enemy_frame = robot_frame[enemy_index * 4 +: 4];
   integer enemy_i;
   always @(*) begin
       enemy_index = 5'd0;
       enemy_in_bounds = 1'b0;
       selected_enemy_x = 10'd0;
       selected_enemy_y = 10'd0;
       selected_enemy_width = 8'd0;
       selected_enemy_height = 8'd0;
       // Check all 18 enemy hitboxes.
       for (enemy_i = 0; enemy_i < 18; enemy_i = enemy_i + 1) begin
           if (robot_active[enemy_i] && pixel_x >= robot_x[enemy_i * 10 +: 10] && pixel_x < (robot_x[enemy_i * 10 +: 10] + enemy_width[enemy_i * 8 +: 8]) &&
               pixel_y >= robot_y[enemy_i * 10 +: 10] && pixel_y < (robot_y[enemy_i * 10 +: 10] + enemy_height[enemy_i * 8 +: 8])) begin
               enemy_index = enemy_i;
               enemy_in_bounds = 1'b1;
               selected_enemy_x = robot_x[enemy_i * 10 +: 10];
               selected_enemy_y = robot_y[enemy_i * 10 +: 10];
               selected_enemy_width = enemy_width[enemy_i * 8 +: 8];
               selected_enemy_height = enemy_height[enemy_i * 8 +: 8];
           end
       end
   end
   wire [9:0] enemy_dx;
   wire [9:0] enemy_dy;
   assign enemy_dx = pixel_x - selected_enemy_x;
   assign enemy_dy = pixel_y - selected_enemy_y;
   // Each sprite ROM uses its own row width to calculate the address.
   wire [13:0] robot_address_full;
   wire [13:0] skeleton_address_full;
   wire [13:0] tank_address_full;
   wire [8:0] robot_sprite_addr;
   wire [8:0] skeleton_sprite_addr;
   wire [8:0] tank_sprite_addr;
   assign robot_address_full = (enemy_dy * 14'd12) + enemy_dx;
   assign skeleton_address_full = (enemy_dy * 14'd10) + enemy_dx;
   assign tank_address_full = (enemy_dy * 14'd24) + enemy_dx;
   assign robot_sprite_addr = robot_address_full[8:0];
   assign skeleton_sprite_addr = skeleton_address_full[8:0];
   assign tank_sprite_addr = tank_address_full[8:0];
   wire robot_sprite_pixel;
   wire skeleton_sprite_pixel;
   wire tank_sprite_pixel;
   robot_sprite_rom ROBOT_ROM(
       .frame_select(current_enemy_frame),
       .pixel_addr(robot_sprite_addr),
       .sprite_pixel(robot_sprite_pixel)
   );
   skeleton_sprite_rom SKELETON_ROM(
       .frame_select(current_enemy_frame),
       .pixel_addr(skeleton_sprite_addr),
       .sprite_pixel(skeleton_sprite_pixel)
   );
   tank_sprite_rom TANK_ROM(
       .frame_select(current_enemy_frame),
       .pixel_addr(tank_sprite_addr),
       .sprite_pixel(tank_sprite_pixel)
   );
   reg enemy_sprite_pixel;
   always @(*) begin
       case (current_enemy_type)
           ROBOT: enemy_sprite_pixel = robot_sprite_pixel;
           SKELETON: enemy_sprite_pixel = skeleton_sprite_pixel;
           TANK: enemy_sprite_pixel = tank_sprite_pixel;
           default: enemy_sprite_pixel = 1'b0;
       endcase
   end
	 // ------------------------------------------------------------
    // Determine whether the current pixel is inside the maze
    // ------------------------------------------------------------
    always @(*) begin
        if (
            (pixel_x >= MAZE_START_X) &&
            (pixel_x < MAZE_START_X + MAZE_W) &&
            (pixel_y >= MAZE_START_Y) &&
            (pixel_y < MAZE_START_Y + MAZE_H)
        )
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
    reg [1:0] selected_laser_type;
    always @(*) begin
        laser_in_bounds = 1'b0;
        selected_laser_owner = 1'b0;
        selected_laser_x = 10'd0;
        selected_laser_y = 10'd0;
        selected_laser_type = ROBOT;
        for (laser_i = 0; laser_i < 26; laser_i = laser_i + 1) begin
            if (laser_active[laser_i] && pixel_x >= laser_x_pos[laser_i * 10 +: 10] && pixel_x < laser_x_pos[laser_i * 10 +: 10] + 10'd4 &&
                pixel_y >= laser_y_pos[laser_i * 10 +: 10] && pixel_y < laser_y_pos[laser_i * 10 +: 10] + 10'd4) begin
                laser_in_bounds = 1'b1;
                selected_laser_owner = laser_owner[laser_i];
                selected_laser_x = laser_x_pos[laser_i * 10 +: 10];
                selected_laser_y = laser_y_pos[laser_i * 10 +: 10];
                // Determine which enemy fired this laser.
                if (laser_i >= 8)
                    selected_laser_type = enemy_type[(laser_i - 8) * 2 +: 2];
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
                    b = 8'd255;
                end
                default: begin
                    r = 8'd0;
                    g = 8'd0;
                    b = 8'd0;
                end
            endcase
        end
        if (display_active && player_visible && pixel_x >= player_x && pixel_x < player_x + 10'd12 &&
            pixel_y >= player_y && pixel_y < player_y + 10'd24 && sprite_pixel) begin
            r = 8'd0;
            g = 8'd255;
            b = 8'd0;
        end
        // Robots = red, skeletons = yellow, tanks = orange.
        if (display_active && enemy_in_bounds && enemy_sprite_pixel) begin
            case (current_enemy_type)
                ROBOT: begin
                    r = 8'd255;
                    g = 8'd0;
                    b = 8'd0;
                end
                SKELETON: begin
                    r = 8'd255;
                    g = 8'd255;
                    b = 8'd0;
                end
                TANK: begin
                    r = 8'd255;
                    g = 8'd128;
                    b = 8'd0;
                end
                default: begin
                    r = 8'd0;
                    g = 8'd0;
                    b = 8'd0;
                end
            endcase
        end
        // Player lasers = green
        // Robot lasers = red, skeleton lasers = yellow, tank lasers = orange
        if (display_active && laser_in_bounds) begin
            if (selected_laser_owner == 1'b0) begin
                r = 8'd0;
                g = 8'd255;
                b = 8'd0;
            end
            else begin
                case (selected_laser_type)
                    ROBOT: begin
                        r = 8'd255;
                        g = 8'd0;
                        b = 8'd0;
                    end
                    SKELETON: begin
                        r = 8'd255;
                        g = 8'd255;
                        b = 8'd0;
                    end
                    TANK: begin
                        r = 8'd255;
                        g = 8'd128;
                        b = 8'd0;
                    end
                    default: begin
                        r = 8'd255;
                        g = 8'd0;
                        b = 8'd0;
                    end
                endcase
            end
        end
    end
    assign VGA_R = r;
    assign VGA_G = g;
    assign VGA_B = b;
endmodule