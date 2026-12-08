module enemy_spawner(
    input wire clk,
    input wire reset_n,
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
    output reg robots_ready
);
    // ------------------------------------------------
    // Maze dimensions
    // ------------------------------------------------
    localparam MAZE_START_X = 10'd104;
    localparam MAZE_START_Y = 10'd24;
    localparam CELL_SIZE    = 10'd36;
    localparam ROBOT_WIDTH  = 8'd12;
    localparam ROBOT_HEIGHT = 8'd24;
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
    // Robot count and spawn tracking
    // ------------------------------------------------
    reg [4:0] target_count;
    reg [4:0] spawned_count;
    reg [4:0] slot_index;
    reg [11:0] search_attempts;
    reg [9:0] pending_x;
    reg [9:0] pending_y;
    // ------------------------------------------------
    // Random candidate cell and position
    // ------------------------------------------------
    wire [3:0] candidate_col;
    wire [3:0] candidate_row;
    wire [4:0] candidate_offset_x;
    wire [3:0] candidate_offset_y;
    assign candidate_col = 4'd1 + (lfsr[3:0] % 4'd10);
    assign candidate_row = 4'd1 + (lfsr[7:4] % 4'd10);
    assign candidate_offset_x = lfsr[12:8] % 5'd25;
    assign candidate_offset_y = lfsr[15:12] % 4'd13;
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
    // Check candidate against existing robot hitboxes
    // ------------------------------------------------
    reg overlaps_existing_robot;
    reg candidate_valid;
    integer j;
    always @(*) begin
        overlaps_existing_robot = 1'b0;
        for (j = 0; j < 18; j = j + 1) begin
            if (enemy_active[j]) begin
                if ((candidate_x < (enemy_x[j * 10 +: 10] + 10'd12)) && ((candidate_x + 10'd12) > enemy_x[j * 10 +: 10]) && (candidate_y < (enemy_y[j * 10 +: 10] + 10'd24))
						  && ((candidate_y + 10'd24) > enemy_y[j * 10 +: 10]))
                    overlaps_existing_robot = 1'b1;
            end
        end
    end
    // ------------------------------------------------
    // Candidate must be safe to spawn
    // ------------------------------------------------
    always @(*) begin
        candidate_valid = 1'b0;
        if (candidate_cell_data == EMPTY && !inside_player_spawn_area && !overlaps_existing_robot)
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
            enemy_active <= 18'd0;
            enemy_spawn <= 18'd0;
            enemy_spawn_x <= 180'd0;
            enemy_spawn_y <= 180'd0;
            enemy_type <= 36'd0;
            enemy_width <= 144'd0;
            enemy_height <= 144'd0;
            robots_ready <= 1'b0;
            for (i = 0; i < 18; i = i + 1) begin
                enemy_width[i * 8 +: 8] <= ROBOT_WIDTH;
                enemy_height[i * 8 +: 8] <= ROBOT_HEIGHT;
            end
        end 
		  else begin
            // Spawn signals are one-clock pulses
            enemy_spawn <= 18'd0;
            // Deactivate defeated enemies
            for (i = 0; i < 18; i = i + 1) begin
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
                robots_ready <= 1'b0;
            end 
				else begin
                case (state)
                    WAIT_MAZE: begin
                        state <= PICK_COUNT;
                    end
                    PICK_COUNT: begin
                        target_count <= 5'd5 + {3'b000, lfsr[1:0]}; // 5-8 Temporarily from 10-17
                        spawned_count <= 0;
                        slot_index <= 0;
                        search_attempts <= 0;
                        state <= SEARCH;
                    end
                    // --------------------------------
                    // Search for a valid robot position
                    // --------------------------------
                    SEARCH: begin
                        if (candidate_valid) begin
                            pending_x <= candidate_x;
                            pending_y <= candidate_y;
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
                        enemy_type[slot_index * 2 +: 2] <= 2'b00;
                        enemy_width[slot_index * 8 +: 8] <= ROBOT_WIDTH;
                        enemy_height[slot_index * 8 +: 8] <= ROBOT_HEIGHT;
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
							   robots_ready <= 1'b1;
						  end
                    default: begin
                        state <= WAIT_MAZE;
                    end
                endcase
            end
        end
    end
endmodule