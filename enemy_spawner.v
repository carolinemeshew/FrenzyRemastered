module enemy_spawner(
    input wire clk,
    input wire reset_n,
	 input wire [9:0] level,
    // Maze information
    input wire generation_complete,
    input wire [575:0] collision_map,
    input wire [9:0] spawn_x,
    input wire [9:0] spawn_y,
    // Current enemy positions and defeat signals
    input wire [179:0] enemy_x,
    input wire [179:0] enemy_y,
    input wire [17:0] enemy_defeated,
    // Enemy activation and spawn information
    output reg [17:0] enemy_active,
    output reg [17:0] enemy_spawn,
    output reg [179:0] enemy_spawn_x,
    output reg [179:0] enemy_spawn_y,
    // Future enemy type support
    output reg [35:0] enemy_type,
    output reg [143:0] enemy_width,
    output reg [143:0] enemy_height,
    output reg enemies_ready
);
    // ------------------------------------------------
    // Maze dimensions
    // ------------------------------------------------
    localparam MAZE_START_X = 10'd104;
    localparam MAZE_START_Y = 10'd24;
    localparam CELL_SIZE = 10'd36;
    localparam ROBOT_WIDTH = 8'd12;
    localparam ROBOT_HEIGHT = 8'd24;
	 localparam SKELETON_WIDTH = 8'd10;
    localparam SKELETON_HEIGHT = 8'd30;
    localparam TANK_WIDTH = 8'd24;
    localparam TANK_HEIGHT = 8'd18;
	 localparam ROBOT    = 2'b00;
    localparam SKELETON = 2'b01;
    localparam TANK     = 2'b10;
    localparam EMPTY = 4'b0000;
    // ------------------------------------------------
    // Spawner states
    // ------------------------------------------------
    localparam WAIT_MAZE = 3'd0;
	 localparam PICK_COUNT = 3'd1;
	 localparam SEARCH = 3'd2;
	 localparam COMMIT = 3'd3;
	 localparam DONE = 3'd4;
    reg [2:0] state;
    // ------------------------------------------------
    // Random number generator
    // ------------------------------------------------
    reg [15:0] lfsr;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            lfsr <= 16'hACE1;
        else
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
    end
    // ------------------------------------------------
    // Enemy count and spawn tracking
    // ------------------------------------------------
    reg [4:0] target_count;
    reg [4:0] spawned_count;
    reg [4:0] slot_index;
    reg [11:0] search_attempts;
    reg [9:0] pending_x;
    reg [9:0] pending_y;
	 reg [1:0] pending_type;
    reg [7:0] pending_width;
    reg [7:0] pending_height;
	 // ------------------------------------------------
    // Select the enemy type for the next slot
    // ------------------------------------------------
    reg [1:0] selected_type;
    reg [7:0] selected_width;
    reg [7:0] selected_height;
    always @(*) begin
        selected_type = ROBOT;
        // Levels 1-10: robot count increases on every even level
        if (level <= 10) begin
            selected_type = ROBOT;
        end
        // Levels 11-12: 8 robots and 2 skeletons.
        else if (level <= 12) begin
            if (spawned_count < 8)
                selected_type = ROBOT;
            else
                selected_type = SKELETON;
        end
        // Levels 13-14: 6 robots, 2 skeletons, 2 tanks.
        else if (level <= 14) begin
            if (spawned_count < 6)
                selected_type = ROBOT;
            else if (spawned_count < 8)
                selected_type = SKELETON;
            else
                selected_type = TANK;
        end
        // Levels 15-16: 4 robots, 4 skeletons, 2 tanks
        else if (level <= 16) begin
            if (spawned_count < 4)
                selected_type = ROBOT;
            else if (spawned_count < 8)
                selected_type = SKELETON;
            else
                selected_type = TANK;
        end
        // Levels 17-18: 2 robots, 4 skeletons, 4 tanks
        else if (level <= 18) begin
            if (spawned_count < 2)
                selected_type = ROBOT;
            else if (spawned_count < 6)
                selected_type = SKELETON;
            else
                selected_type = TANK;
        end
        // Level 19: 10 skeletons
        else if (level == 19) begin
            selected_type = SKELETON;
        end
        // Level 20: 10 tanks
        else if (level == 20) begin
            selected_type = TANK;
        end
        // Every fifth level beginning at level 55:
        // 55 = robots, 60 = tanks, 65 = skeletons, then repeat
        else if ((level >= 55) && (((level - 10'd55) % 10'd5) == 0)) begin
            case (((level - 10'd55) / 10'd5) % 10'd3)
                0: selected_type = ROBOT;
                1: selected_type = TANK;
                2: selected_type = SKELETON;
                default: selected_type = ROBOT;
            endcase
        end
        // Random enemy types on all remaining random levels
        else begin
            case (lfsr[1:0])
                2'b00: selected_type = ROBOT;
                2'b01: selected_type = SKELETON;
                2'b10: selected_type = TANK;
                default: begin
                    if (lfsr[2])
                        selected_type = TANK;
                    else
                        selected_type = ROBOT;
                end
            endcase
        end
        // Set the hitbox dimensions for the selected enemy
        case (selected_type)
            ROBOT: begin
                selected_width = ROBOT_WIDTH;
                selected_height = ROBOT_HEIGHT;
            end
            SKELETON: begin
                selected_width = SKELETON_WIDTH;
                selected_height = SKELETON_HEIGHT;
            end
            TANK: begin
                selected_width = TANK_WIDTH;
                selected_height = TANK_HEIGHT;
            end
            default: begin
                selected_width = ROBOT_WIDTH;
                selected_height = ROBOT_HEIGHT;
            end
        endcase
    end
    // ------------------------------------------------
    // Random candidate cell and position
    // ------------------------------------------------
    wire [3:0] candidate_col;
    wire [3:0] candidate_row;
    assign candidate_col = 4'd1 + (lfsr[3:0] % 4'd10);
    assign candidate_row = 4'd1 + (lfsr[7:4] % 4'd10);
    // The full enemy hitbox must fit inside its selected cell.
    reg [5:0] candidate_offset_x;
	 reg [5:0] candidate_offset_y;
	 always @(*) begin
		  case (selected_type)
			   ROBOT: begin
					 candidate_offset_x = lfsr[7:0] % 8'd25;
					 candidate_offset_y = lfsr[15:8] % 8'd13;
			   end
			   SKELETON: begin
					 candidate_offset_x = lfsr[7:0] % 8'd27;
					 candidate_offset_y = lfsr[15:8] % 8'd7;
			   end
			   TANK: begin
					 candidate_offset_x = lfsr[7:0] % 8'd13;
					 candidate_offset_y = lfsr[15:8] % 8'd19;
			   end
			   default: begin
					 candidate_offset_x = 6'd0;
					 candidate_offset_y = 6'd0;
			   end
		  endcase
	 end
	 wire [9:0] candidate_x;
    wire [9:0] candidate_y;
    assign candidate_x = MAZE_START_X + (candidate_col * CELL_SIZE) + candidate_offset_x;
    assign candidate_y = MAZE_START_Y + (candidate_row * CELL_SIZE) + candidate_offset_y;
    // ------------------------------------------------
    // Find the player's protected 4x4 spawn area
    //
    // maze spawn_x = cell X + 12
    // maze spawn_y = cell Y + 6
    // ------------------------------------------------
    wire [4:0] player_spawn_col;
	 wire [4:0] player_spawn_row;
	 wire [9:0] player_spawn_col_full;
	 wire [9:0] player_spawn_row_full;
	 assign player_spawn_col_full = (spawn_x - 10'd116) / CELL_SIZE;
	 assign player_spawn_row_full = (spawn_y - 10'd30) / CELL_SIZE;
	 assign player_spawn_col = player_spawn_col_full[4:0];
	 assign player_spawn_row = player_spawn_row_full[4:0];
    wire inside_player_spawn_area;
    assign inside_player_spawn_area = (candidate_col >= player_spawn_col) && (candidate_col < player_spawn_col + 5'd4) && 
												  (candidate_row >= player_spawn_row) && (candidate_row < player_spawn_row + 5'd4);
    // ------------------------------------------------
    // Look up the candidate maze cell
    // ------------------------------------------------
    wire [7:0] candidate_cell_index;
    wire [3:0] candidate_cell_data;
    assign candidate_cell_index = (candidate_row * 8'd12) + candidate_col;
    assign candidate_cell_data =  collision_map[(candidate_cell_index * 4) +: 4];
    // ------------------------------------------------
    // Check candidate against existing enemy hitboxes
    // ------------------------------------------------
    reg overlaps_existing_enemy;
    reg candidate_valid;
    integer j;
    always @(*) begin
        overlaps_existing_enemy = 1'b0;
        for (j = 0; j < 14; j = j + 1) begin
            if (enemy_active[j]) begin
                if ((candidate_x < (enemy_x[j * 10 +: 10] + enemy_width[j * 8 +: 8])) && ((candidate_x + selected_width) > enemy_x[j * 10 +: 10]) &&
                    (candidate_y < (enemy_y[j * 10 +: 10] + enemy_height[j * 8 +: 8])) &&((candidate_y + selected_height) > enemy_y[j * 10 +: 10]))
                    overlaps_existing_enemy = 1'b1;
            end
        end
    end
    // ------------------------------------------------
    // Candidate must be safe to spawn
    // ------------------------------------------------
    always @(*) begin
        candidate_valid = 1'b0;

        if (candidate_cell_data == EMPTY &&
            !inside_player_spawn_area &&
            !overlaps_existing_enemy)
            candidate_valid = 1'b1;
    end
    // ------------------------------------------------
    // Main spawner controller
    // ------------------------------------------------
    integer i;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= WAIT_MAZE;
            target_count <= 0;
            spawned_count <= 0;
            slot_index <= 0;
            search_attempts <= 0;
            pending_x <= 0;
            pending_y <= 0;
            pending_type <= ROBOT;
            pending_width <= ROBOT_WIDTH;
            pending_height <= ROBOT_HEIGHT;
            enemy_active <= 18'd0;
            enemy_spawn <= 18'd0;
            enemy_spawn_x <= 180'd0;
            enemy_spawn_y <= 180'd0;
            enemy_type <= 36'd0;
            enemy_width <= 144'd0;
            enemy_height <= 144'd0;
            enemies_ready <= 1'b0;
            for (i = 0; i < 14; i = i + 1) begin
                enemy_width[i * 8 +: 8] <= ROBOT_WIDTH;
                enemy_height[i * 8 +: 8] <= ROBOT_HEIGHT;
            end
        end 
		  else begin
            // Spawn signals are one-clock pulses
            enemy_spawn <= 18'd0;
            // Deactivate defeated enemies
            for (i = 0; i < 14; i = i + 1) begin
                if (enemy_defeated[i])
                    enemy_active[i] <= 1'b0;
            end
            // Wait for a fresh maze generation
            if (!generation_complete) begin
                state <= WAIT_MAZE;
                target_count <= 0;
                spawned_count <= 0;
                slot_index <= 0;
                search_attempts <= 0;
                enemy_active <= 18'd0;
                enemies_ready <= 1'b0;
            end 
				else begin
                case (state)
                    WAIT_MAZE: begin
                        state <= PICK_COUNT;
                    end
                    PICK_COUNT: begin
                        // Levels 1-10: begin with 5 robots and add one robot for every even-numbered level
                        if (level <= 10) begin
                            target_count <= 5'd5 + (level / 10'd2);
                        end
                        // Levels 11-20 have fixed enemy counts
                        else if (level <= 20) begin
                            target_count <= 5'd10;
                        end
                        // Levels 21-30: random 8-14 enemies
                        else if (level <= 30) begin
                            target_count <= 5'd8 + (lfsr[3:0] % 4'd7);
                        end
                        // Levels 31-54 and non-special levels after 55: random 10-14 enemies
                        else if ( (level < 55) || (((level - 10'd55) % 10'd5) != 0)) begin
									 target_count <= 5'd10 + (lfsr[4:0] % 5'd5);
                        end
                        // Special levels: all 14 enemies are one type
                        else begin
                            target_count <= 5'd14;
                        end
                        spawned_count <= 0;
                        slot_index <= 0;
                        search_attempts <= 0;
                        state <= SEARCH;
                    end
                    // --------------------------------
                    // Search for a valid enemy position
                    // --------------------------------
                    SEARCH: begin
                        if (candidate_valid) begin
                            pending_x <= candidate_x;
                            pending_y <= candidate_y;
                            pending_type <= selected_type;
                            pending_width <= selected_width;
                            pending_height <= selected_height;
                            state <= COMMIT;
                        end 
								else begin
                            if (search_attempts == 12'd4095) begin
                                state <= DONE;
                            end 
									 else begin
                                search_attempts <= search_attempts + 1'b1;
                            end
                        end
                    end
                    // --------------------------------
                    // Activate the selected robot
                    // --------------------------------
                    COMMIT: begin
                        enemy_spawn_x[slot_index * 10 +: 10] <= pending_x;
                        enemy_spawn_y[slot_index * 10 +: 10] <= pending_y;
                        enemy_type[slot_index * 2 +: 2] <= pending_type;
                        enemy_width[slot_index * 8 +: 8] <= pending_width;
                        enemy_height[slot_index * 8 +: 8] <= pending_height;
                        enemy_spawn[slot_index] <= 1'b1;
                        enemy_active[slot_index] <= 1'b1;
                        spawned_count <= spawned_count + 1'b1;
                        search_attempts <= 0;
                        if (spawned_count + 1'b1 >= target_count) begin
                            state <= DONE;
                        end 
								else begin
                            slot_index <= slot_index + 1'b1;
                            state <= SEARCH;
                        end
                    end
						  DONE: begin
							   enemies_ready <= 1'b1;
						  end
                    default: begin
                        state <= WAIT_MAZE;
                    end
                endcase
            end
        end
    end
endmodule