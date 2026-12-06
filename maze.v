module maze(
    input clk,
    input rst,
    input new_room,
    input [4:0] read_row,
    input [4:0] read_col,
    output wire [3:0] cell_data,
    output wire generation_complete,
	 output wire [9:0] spawn_x,
    output wire [9:0] spawn_y,
	 input [9:0] player_x,
	 input [9:0] player_y,
	 input [9:0] next_x,
    input [9:0] next_y,
	 output wire exit_reached,
	 output reg movement_allowed
	 output wire [575:0] collision_map
);
    // ------------------------------------------------------------
    // Maze memory and generation registers
    // ------------------------------------------------------------
    reg [3:0] maze_memory [0:143];
    reg [4:0] gen_row;
    reg [4:0] gen_col;
    reg [4:0] spawn_row;
    reg [4:0] spawn_col;
    // Exactly five exits are generated for every room.
    reg [2:0] exit_count;
    reg [4:0] exit_rows [0:4];
    reg [4:0] exit_cols [0:4];
    reg [1:0] exit_sides [0:4];
    // Current random exit candidate
    reg [4:0] candidate_row;
    reg [4:0] candidate_col;
    reg [1:0] candidate_side;
    reg exit_candidate_valid;
    // FSM
    reg [3:0] state;
    reg [3:0] next_state;
    // 16-bit pseudo-random number generator
    reg [15:0] lfsr;
    // Wall-generation helpers
    reg [3:0] current_cell;
    reg [3:0] new_cell;
    reg near_spawn;
    reg wall_h_here;
    reg wall_v_here;
    integer exit_check;
	 wire [10:0] player_center_x;
	 wire [10:0] player_center_y;
	 integer player_cell_index;
	 reg [3:0] player_cell_data;
	 reg exit_reached_reg;
	 // Collision helpers
	 integer first_row;
	 integer last_row;
	 integer first_col;
	 integer last_col;
	 integer check_row;
	 integer check_col;
	 integer row_offset;
	 integer col_offset;
	 integer cell_left;
	 integer cell_right;
	 integer cell_top;
	 integer cell_bottom;
	 integer wall_x;
	 integer wall_y;
    // ------------------------------------------------------------
    // Cell types
    // ------------------------------------------------------------
    parameter EMPTY        = 4'b0000,
              WALL_H       = 4'b0001,
              WALL_V       = 4'b0010,
              EXIT         = 4'b0011,
              PLAYER_SPAWN = 4'b0100,
				  WALL_H_MID = 4'b1010,
				  WALL_V_MID = 4'b1011,
              WALL_CROSS   = 4'b0101,
              WALL_H_END   = 4'b0110,
              WALL_V_END   = 4'b0111,
              EXIT_H_END   = 4'b1000,
              EXIT_V_END   = 4'b1001;
    // ------------------------------------------------------------
    // FSM states
    // ------------------------------------------------------------
    parameter IDLE             = 4'd0,
              CLEAR_GRID       = 4'd1,
              CREATE_BORDER    = 4'd2,
              SELECT_SPAWN     = 4'd3,
              RESERVE_LOCATIONS= 4'd4,
              GENERATE_EXIT    = 4'd5,
              MAKE_EXIT        = 4'd6,
              GENERATE_WALLS   = 4'd7,
              DONE             = 4'd8;
    // ------------------------------------------------------------
    // Next-state logic
    // ------------------------------------------------------------
    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                if (new_room)
                    next_state = CLEAR_GRID;
                else
                    next_state = IDLE;
            end
            CLEAR_GRID: begin
                if (gen_row == 5'd11 && gen_col == 5'd11)
                    next_state = CREATE_BORDER;
                else
                    next_state = CLEAR_GRID;
            end
            CREATE_BORDER: begin
                if (gen_row == 5'd11 && gen_col == 5'd11)
                    next_state = SELECT_SPAWN;
                else
                    next_state = CREATE_BORDER;
            end
            SELECT_SPAWN:
                next_state = RESERVE_LOCATIONS;
            RESERVE_LOCATIONS:
                next_state = GENERATE_EXIT;
            GENERATE_EXIT: begin
                if (exit_candidate_valid)
                    next_state = MAKE_EXIT;
                else
                    next_state = GENERATE_EXIT;
            end
            MAKE_EXIT: begin
                if (exit_count == 3'd4)
                    next_state = GENERATE_WALLS;
                else
                    next_state = GENERATE_EXIT;
            end
            GENERATE_WALLS: begin
                if (gen_row == 5'd11 && gen_col == 5'd11)
                    next_state = DONE;
                else
                    next_state = GENERATE_WALLS;
            end
            DONE: begin
                if (new_room)
                    next_state = CLEAR_GRID;
                else
                    next_state = DONE;
            end
            default:
                next_state = IDLE;
        endcase
    end
    // ------------------------------------------------------------
    // State register
    // ------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst)
            state <= IDLE;
        else
            state <= next_state;
    end
    // ------------------------------------------------------------
    // LFSR random-number generator
    // ------------------------------------------------------------
    initial begin
		  lfsr = 16'd68;
	 end
	 always @(posedge clk) begin
		  lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
	 end
    // ------------------------------------------------------------
    // Random exit candidate generation
    //
    // Exit side encoding:
    // 00 = top, 01 = bottom, 10 = left, 11 = right
    //
    // Corners are excluded. Exits on the same side cannot overlap
    // or be immediately adjacent.
    // -----------------------------------------------------------
    always @(*) begin
        candidate_side = lfsr[1:0];
        candidate_row  = 5'd0;
        candidate_col  = 5'd0;
        case (candidate_side)
				 2'b00: begin // Top
					  candidate_row = 5'd0;
					  candidate_col = (lfsr[6:2] % 9) + 5'd1;
				 end // Bottom
				 2'b01: begin
					  candidate_row = 5'd11;
					  candidate_col = (lfsr[6:2] % 9) + 5'd1;
				 end
				 2'b10: begin // Left
					  candidate_row = (lfsr[6:2] % 9) + 5'd1;
					  candidate_col = 5'd0;
				 end
				 2'b11: begin // Right
					  candidate_row = (lfsr[6:2] % 9) + 5'd1;
					  candidate_col = 5'd11;
				 end
		  endcase
        exit_candidate_valid = 1'b1;
        for (exit_check = 0; exit_check < 5;
             exit_check = exit_check + 1) begin
            if (exit_check < exit_count) begin
                if (candidate_side == exit_sides[exit_check]) begin
                    // Top and bottom exits: compare columns.
                    if ((candidate_side == 2'b00 ||
                         candidate_side == 2'b01) &&
                        candidate_row == exit_rows[exit_check] &&
                        ((candidate_col == exit_cols[exit_check]) ||
                         (candidate_col == exit_cols[exit_check] + 5'd1) ||
                         (candidate_col + 5'd1 == exit_cols[exit_check])))
                        exit_candidate_valid = 1'b0;
                    // Left and right exits: compare rows.
                    if ((candidate_side == 2'b10 ||
                         candidate_side == 2'b11) &&
                        candidate_col == exit_cols[exit_check] &&
                        ((candidate_row == exit_rows[exit_check]) ||
                         (candidate_row == exit_rows[exit_check] + 5'd1) ||
                         (candidate_row + 5'd1 == exit_rows[exit_check])))
                        exit_candidate_valid = 1'b0;
                end
            end
        end
    end
    // ------------------------------------------------------------
    // Random obstacle-generation logic
    //
    // Obstacles are placed throughout the interior rather than
    // at fixed row/column intervals. The player spawn area is kept
    // clear. The LFSR chooses whether a horizontal or vertical
    // obstacle is started at each eligible cell.
    // ------------------------------------------------------------
    always @(*) begin
		  current_cell = maze_memory[(gen_row * 12) + gen_col];
		  near_spawn = (gen_row >= spawn_row) && (gen_row <= spawn_row + 5'd3) && (gen_col >= spawn_col) && (gen_col <= spawn_col + 5'd3);
		  wall_h_here = 1'b0;
		  wall_v_here = 1'b0;
		  new_cell = current_cell;
		  if ((gen_row > 5'd1) && (gen_row < 5'd10) && (gen_col > 5'd1) && (gen_col < 5'd10) && !near_spawn && (current_cell == EMPTY)) begin
			   // HORIZONTAL WALL: three cells long
			   if ((gen_col < 5'd9) && (maze_memory[(gen_row * 12) + gen_col + 1] == EMPTY) && (maze_memory[(gen_row * 12) + gen_col + 2] == EMPTY) &&
					 (maze_memory[((gen_row - 1) * 12) + gen_col] == EMPTY) && (maze_memory[((gen_row - 1) * 12) + gen_col + 1] == EMPTY) && (maze_memory[((gen_row - 1) * 12) + gen_col + 2] == EMPTY) &&
					 (maze_memory[((gen_row + 1) * 12) + gen_col] == EMPTY) && (maze_memory[((gen_row + 1) * 12) + gen_col + 1] == EMPTY) && (maze_memory[((gen_row + 1) * 12) + gen_col + 2] == EMPTY) &&
					 !((gen_row >= spawn_row) && (gen_row <= spawn_row + 5'd3) && (gen_col + 5'd1 >= spawn_col) && (gen_col + 5'd1 <= spawn_col + 5'd3)) && !((gen_row >= spawn_row) &&
					 (gen_row <= spawn_row + 5'd3) && (gen_col + 5'd2 >= spawn_col) && (gen_col + 5'd2 <= spawn_col + 5'd3)) && (lfsr[3:0] < 4'd5))
					 wall_h_here = 1'b1;
			   // VERTICAL WALL: three cells long
			   if ((gen_row < 5'd9) && (maze_memory[((gen_row + 1) * 12) + gen_col] == EMPTY) && (maze_memory[((gen_row + 2) * 12) + gen_col] == EMPTY) &&
					 (maze_memory[(gen_row * 12) + gen_col - 1] == EMPTY) && (maze_memory[((gen_row + 1) * 12) + gen_col - 1] == EMPTY) && (maze_memory[((gen_row + 2) * 12) + gen_col - 1] == EMPTY) &&
					 (maze_memory[(gen_row * 12) + gen_col + 1] == EMPTY) && (maze_memory[((gen_row + 1) * 12) + gen_col + 1] == EMPTY) && (maze_memory[((gen_row + 2) * 12) + gen_col + 1] == EMPTY) &&
					 !((gen_row + 5'd1 >= spawn_row) && (gen_row + 5'd1 <= spawn_row + 5'd3) && (gen_col >= spawn_col) && (gen_col <= spawn_col + 5'd3)) && !((gen_row + 5'd2 >= spawn_row) &&
					 (gen_row + 5'd2 <= spawn_row + 5'd3) && (gen_col >= spawn_col) && gen_col <= spawn_col + 5'd3) && (lfsr[7:4] <= 4'd5))
					 wall_v_here = 1'b1;
			  if (wall_h_here && wall_v_here)
				   new_cell = WALL_CROSS;
			  else if (wall_h_here)
				   new_cell = WALL_H;
			  else if (wall_v_here)
				   new_cell = WALL_V;
			  if (wall_h_here && wall_v_here)
				   new_cell = WALL_CROSS;
			  else if (wall_h_here)
				   new_cell = WALL_H;
			  else if (wall_v_here)
				   new_cell = WALL_V;
		  end
		end
    // ------------------------------------------------------------
    // Main generation process
    // ------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            gen_row    <= 5'd0;
            gen_col    <= 5'd0;
            spawn_row  <= 5'd0;
            spawn_col  <= 5'd0;
            exit_count <= 3'd0;
        end
        else begin
            case (state)
                IDLE: begin
                    gen_row <= 5'd0;
                    gen_col <= 5'd0;
                end
                // Clear all 640 cells and reset the exit count.
                CLEAR_GRID: begin
                    maze_memory[(gen_row * 12) + gen_col] <= EMPTY;
                    exit_count <= 3'd0;
                    if (gen_col < 5'd11)
                        gen_col <= gen_col + 5'd1;
                    else begin
                        gen_col <= 5'd0;
                        if (gen_row < 5'd11)
                            gen_row <= gen_row + 5'd1;
                        else
                            gen_row <= 5'd0;
                    end
                end
                // Build the solid outer border.
                CREATE_BORDER: begin
                    if ((gen_row == 5'd0 || gen_row == 5'd11) && (gen_col == 5'd0 || gen_col == 5'd11))
                        maze_memory[(gen_row * 12) + gen_col] <= WALL_CROSS;
                    else if (gen_row == 5'd0 || gen_row == 5'd11)
                        maze_memory[(gen_row * 12) + gen_col] <= WALL_H;
                    else if (gen_col == 5'd0 || gen_col == 5'd11)
                        maze_memory[(gen_row * 12) + gen_col] <= WALL_V;
                    if (gen_col < 5'd11)
                        gen_col <= gen_col + 5'd1;
                    else begin
                        gen_col <= 5'd0;
                        if (gen_row < 5'd11)
                            gen_row <= gen_row + 5'd1;
                        else
                            gen_row <= 5'd0;
                    end
                end
                // Select a player starting position with room
                // for the protected 4-by-4 spawn area.
                SELECT_SPAWN: begin
						  spawn_row <= (lfsr[6:2] % 6) + 5'd2;
						  spawn_col <= (lfsr[11:7] % 6) + 5'd2;
					 end
                // Mark the player's spawn cell.
                // The surrounding 4-by-4 area is protected by
                // near_spawn during obstacle generation.
                RESERVE_LOCATIONS:
                    maze_memory[(spawn_row * 12) + spawn_col] <= PLAYER_SPAWN;
                // Capture a valid random exit candidate.
                GENERATE_EXIT: begin
                    if (exit_candidate_valid) begin
                        exit_rows[exit_count] <= candidate_row;
                        exit_cols[exit_count] <= candidate_col;
                        exit_sides[exit_count] <= candidate_side;
                    end
                end
                // Open the border at the selected exit and add
                // its end graphic. Exactly five are generated.
                MAKE_EXIT: begin
                    maze_memory[(exit_rows[exit_count] * 12) + exit_cols[exit_count]] <= EXIT;
                    if (exit_sides[exit_count] == 2'b00 || exit_sides[exit_count] == 2'b01)
                        maze_memory[(exit_rows[exit_count] * 12) + exit_cols[exit_count] + 5'd1] <= EXIT_H_END;
                    else
                        maze_memory[((exit_rows[exit_count] + 5'd1) * 12) + exit_cols[exit_count]] <= EXIT_V_END;
                    exit_count <= exit_count + 3'd1;
                end
                // Generate randomized interior obstacles.
                GENERATE_WALLS: begin
						  if (wall_h_here || wall_v_here)
								 maze_memory[(gen_row * 12) + gen_col] <= new_cell;
						  if (wall_h_here) begin
								 maze_memory[(gen_row * 12) + gen_col + 5'd1] <= WALL_H_MID;
								 maze_memory[(gen_row * 12) + gen_col + 5'd2] <= WALL_H_END;
						  end
						  if (wall_v_here) begin
								 maze_memory[((gen_row + 5'd1) * 12) + gen_col] <= WALL_V_MID;
								 maze_memory[((gen_row + 5'd2) * 12) + gen_col] <= WALL_V_END;
						  end
						  if (gen_col < 5'd11)
                        gen_col <= gen_col + 5'd1;
                    else begin
                        gen_col <= 5'd0;
                        if (gen_row < 5'd11)
                            gen_row <= gen_row + 5'd1;
                        else begin
                            gen_row <= 5'd0;
                            gen_col <= 5'd0;
                        end
                    end
                end
                DONE: begin
                    // Hold the completed maze until new_room.
                end
                default: begin
                    gen_row <= 5'd0;
                    gen_col <= 5'd0;
                end
            endcase
        end
    end
	 // ------------------------------------------------------------
	 // Player wall collision detection
	 // ------------------------------------------------------------
	 always @(*) begin
		  // Default values
		  collision_detected = 1'b0;
		  movement_allowed = 1'b0;
		  collision_cell = EMPTY;
		  player_left = next_x;
		  player_right = next_x + 11;
		  player_top = next_y;
		  player_bottom = next_y + 23;
		  first_row = 0;
		  last_row = 0;
		  first_col = 0;
		  last_col = 0;
		  check_row = 0;
		  check_col = 0;
		  row_offset = 0;
		  col_offset = 0;
		  cell_left = 0;
		  cell_right = 0;
		  cell_top = 0;
		  cell_bottom = 0;
		  wall_x = 0;
		  wall_y = 0;
		  if (state == DONE) begin
			   if ((player_left >= 104) && (player_right < 536) && (player_top >= 24) && (player_bottom < 456)) begin
					 first_col = (player_left - 104) / 36;
					 last_col  = (player_right - 104) / 36;
					 first_row = (player_top - 24) / 36;
					 last_row  = (player_bottom - 24) / 36;
					 for (row_offset = 0; row_offset < 2;
						   row_offset = row_offset + 1) begin
						  for (col_offset = 0; col_offset < 2; col_offset = col_offset + 1) begin
							    check_row = first_row + row_offset;
							    check_col = first_col + col_offset;
							  if ((check_row <= last_row) && (check_col <= last_col) && (check_row >= 0) && (check_row < 12) &&
									(check_col >= 0) && (check_col < 12)) begin
									 collision_cell = maze_memory[(check_row * 12) + check_col];
									 cell_left = 104 + (check_col * 36);
									 cell_right = cell_left + 35;
									 cell_top = 24 + (check_row * 36);
									 cell_bottom = cell_top + 35;
									 // ------------------------------------
									 // Horizontal wall collision
									 // ------------------------------------
									 if ((collision_cell == WALL_H) || (collision_cell == WALL_H_MID) || (collision_cell == WALL_H_END) ||
										  (collision_cell == WALL_CROSS)) begin
										  wall_y = cell_top;
										  if (check_row == 11)
											   wall_y = cell_top + 31;
										  if ((player_right >= cell_left) && (player_left <= cell_right) && (player_bottom >= wall_y) && 
											   (player_top <= wall_y + 4))
											   collision_detected = 1'b1;
									 end
									 // ------------------------------------
									 // Vertical wall collision
									 // ------------------------------------
									 if ((collision_cell == WALL_V) ||  (collision_cell == WALL_V_MID) || (collision_cell == WALL_V_END) ||
										  (collision_cell == WALL_CROSS)) begin
										  wall_x = cell_left;
										 if (check_col == 11)
											  wall_x = cell_left + 31;
										 if ((player_bottom >= cell_top) && (player_top <= cell_bottom) && (player_right >= wall_x) &&
											  (player_left <= wall_x + 4))
											  collision_detected = 1'b1;
									 end
							   end
						  end
					 end
					 movement_allowed = !collision_detected;
			   end
		  end
	 end
	 // ------------------------------------------------------------
	 // VGA-facing memory interface and instance data
	 // ------------------------------------------------------------
	 assign cell_data = maze_memory[(read_row * 12) + read_col];
	 assign generation_complete = (state == DONE);
	 assign spawn_x = 10'd104 + (spawn_col * 10'd36) + 10'd12;
	 assign spawn_y = 10'd24  + (spawn_row * 10'd36) + 10'd6;
	 // ------------------------------------------------------------
	 // Player exit detection
	 // ------------------------------------------------------------
	 assign player_center_x = {1'b0, player_x} + 11'd6;
	 assign player_center_y = {1'b0, player_y} + 11'd12;
	 always @(*) begin
		  exit_reached_reg = 1'b0;
		  player_cell_index = 0;
		  player_cell_data = EMPTY;
		  if ((player_center_x >= 11'd104) && (player_center_x < 11'd536) && (player_center_y >= 11'd24) && (player_center_y < 11'd456)) begin
			   player_cell_index = (((player_center_y - 11'd24) / 11'd36) * 12) + ((player_center_x - 11'd104) / 11'd36);
			   player_cell_data = maze_memory[player_cell_index];
			   if ((player_cell_data == EXIT) || (player_cell_data == EXIT_H_END) || (player_cell_data == EXIT_V_END))
					 exit_reached_reg = 1'b1;
		  end
	 end
	 assign exit_reached = exit_reached_reg;
	 // Export maze memory for collision detection
	 genvar map_index;
	 generate
		 for (map_index = 0; map_index < 144; map_index = map_index + 1) begin : MAP_EXPORT
			  assign collision_map[map_index*4 +: 4] = maze_memory[map_index];
		 end
	 endgenerate
endmodule