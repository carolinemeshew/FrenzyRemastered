module maze(
input clk, 
input rst, 
input new_room, 
input [4:0] read_row, 
input [4:0] read_col, 
output wire [1:0] cell_data, 
output wire generation_complete
);
// Additional Features: Extended room progression, destructible wall updates

reg [2:0] maze_memory [0:639];
reg path_memory [0:639];
reg visited_memory [0:639];
reg [4:0] gen_row;
reg [4:0] gen_col;
reg [4:0] path_row;
reg [4:0] path_col;
reg [4:0] next_row;
reg [4:0] next_col;
reg [4:0] potential_row;
reg [4:0] potential_col;
reg [4:0] spawn_row;
reg [4:0] spawn_col;
reg [4:0] exit_row;
reg [4:0] exit_col;
reg [1:0] exit_side;
reg [3:0] state;
reg [3:0] next_state;
reg [15:0] lfsr;
reg [23:0] wall_seed; // one random bit per wall segment
reg path_found;
reg [9:0] path_stack [0:639];
reg [9:0] stack_pointer;
reg [9:0] mark_index;
reg [9:0] next_address;
reg found_neighbor;
integer i;
reg [1:0] test_direction;

// Wall generation helpers
reg [2:0] current_cell;
reg [2:0] new_cell;
reg near_spawn;
reg [4:0] h_seg;
reg [4:0] v_seg;
reg wall_h_here;
reg wall_v_here;

// Cell types
parameter EMPTY = 3'b000,
          WALL_H = 3'b001,
			 WALL_V = 3'b010,
          EXIT = 3'b011,
          PLAYER_SPAWN = 3'b100,
			 WALL_CROSS = 3'b101;
			 
// Maze generation states
parameter IDLE = 4'd0,
          CLEAR_GRID = 4'd1,
          CREATE_BORDER = 4'd2,
			 SELECT_SPAWN = 4'd3,
          RESERVE_LOCATIONS = 4'd4,
          GENERATE_EXIT = 4'd5,
          MAKE_EXIT = 4'd6,
          CREATE_PATH = 4'd7,
          MARK_PATH = 4'd8,
			 GENERATE_WALLS = 4'd9,
          DONE = 4'd10;

always @(*) begin
    case (state)
        IDLE: begin
            if (new_room)
                next_state = CLEAR_GRID;
            else
                next_state = IDLE;
        end
        CLEAR_GRID: begin
            if (gen_row == 19 && gen_col == 31)
                next_state = CREATE_BORDER;
            else
                next_state = CLEAR_GRID;
        end
        CREATE_BORDER: begin
            if (gen_row == 19 && gen_col == 31)
                next_state = SELECT_SPAWN;
            else
                next_state = CREATE_BORDER;
        end
		  SELECT_SPAWN:
				next_state = RESERVE_LOCATIONS;
        RESERVE_LOCATIONS:
            next_state = GENERATE_EXIT;
        GENERATE_EXIT:
            next_state = MAKE_EXIT;
        MAKE_EXIT:
            next_state = CREATE_PATH;
        CREATE_PATH: begin
            if (path_found)
                next_state = MARK_PATH;
            else
                next_state = CREATE_PATH;
        end
        MARK_PATH: begin
            if (mark_index == stack_pointer)
                next_state = GENERATE_WALLS;
            else
                next_state = MARK_PATH;
        end
        GENERATE_WALLS: begin
            if (gen_row == 19 && gen_col == 31)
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

always @(posedge clk or negedge rst) begin
    if (!rst)
        state <= IDLE;
    else
        state <= next_state;
end

always @(posedge clk or negedge rst) begin
    if (!rst)
        lfsr <= 16'd68;
    else
        lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
end

always @(*) begin
    next_row = path_row;
    next_col = path_col;
    potential_row = path_row;
    potential_col = path_col;
    next_address = {path_row, path_col};
    found_neighbor = 1'b0;
    test_direction = 2'b00;
    for (i = 0; i < 4; i = i + 1) begin
        test_direction = lfsr[1:0] + i;
        potential_row = path_row;
        potential_col = path_col;
        case (test_direction)
            2'b00: // UP
                potential_row = path_row - 5'd1;
            2'b01: // DOWN
                potential_row = path_row + 5'd1;
            2'b10: // LEFT
                potential_col = path_col - 5'd1;
            2'b11: // RIGHT
                potential_col = path_col + 5'd1;
        endcase
        if (potenial_row < 19 && potential_col < 31) begin
            if (visited_memory[{potential_row, potential_col}] == 1'b0 &&
                !found_neighbor) begin
                next_row = potential_row;
                next_col = potential_col;
                next_address = {potential_row, potential_col};
                found_neighbor = 1'b1;
            end
			end
    end
end

always @(*) begin
    current_cell = maze_memory[{gen_row, gen_col}];
    near_spawn = (gen_row >= spawn_row && gen_row <= spawn_row + 5'd3 &&
                  gen_col >= spawn_col && gen_col <= spawn_col + 5'd3);
    h_seg = ((gen_row / 5) - 1) * 4 + (gen_col / 8);
    v_seg = 12 + ((gen_col / 8) - 1) * 4 + (gen_row / 5);
    wall_h_here = 1'b0;
    wall_v_here = 1'b0;
    if (!near_spawn && current_cell != EXIT && current_cell != PLAYER_SPAWN) begin
        if ((gen_row == 5 || gen_row == 10 || gen_row == 15) && gen_col < 31 &&
            wall_seed[h_seg] &&
            !(path_memory[{gen_row, gen_col}] && path_memory[{gen_row - 5'd1, gen_col}]))
            wall_h_here = 1'b1;
        if ((gen_col == 8 || gen_col == 16 || gen_col == 24) && gen_row < 19 &&
            wall_seed[v_seg] &&
            !(path_memory[{gen_row, gen_col}] && path_memory[{gen_row, gen_col - 5'd1}]))
            wall_v_here = 1'b1;
    end
    // Merge with whatever is already in the cell (border walls)
    new_cell = current_cell;
    if (wall_h_here || wall_v_here) begin
        if ((wall_h_here || current_cell == WALL_H || current_cell == WALL_CROSS) &&
            (wall_v_here || current_cell == WALL_V || current_cell == WALL_CROSS))
            new_cell = WALL_CROSS;
        else if (wall_h_here || current_cell == WALL_H)
            new_cell = WALL_H;
        else
            new_cell = WALL_V;
    end
end

always @(posedge clk or negedge rst) begin
    if (!rst) begin
        gen_row <= 5'd0;
        gen_col <= 5'd0;
        path_row <= 5'd0;
        path_col <= 5'd0;
		  spawn_row <= 5'd0;
        spawn_col <= 5'd0;
        exit_row <= 5'd0;
        exit_col <= 5'd0;
		  exit_side <= 2'b00;
        stack_pointer <= 10'd0;
        mark_index <= 10'd0;
        path_found <= 1'b0;
		  wall_seed <= 24'hA5C3F1;
    end
    else begin
        case (state)
            CLEAR_GRID: begin
                maze_memory[{gen_row, gen_col}] <= EMPTY;
                path_memory[{gen_row, gen_col}] <= 1'b0;
                visited_memory[{gen_row, gen_col}] <= 1'b0;
                if (gen_col < 31)
                    gen_col <= gen_col + 1'b1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1'b1;
                    else begin
                        gen_row <= 5'd0;
                    end
                end
            end
            CREATE_BORDER: begin
					 if ((gen_row == 0 || gen_row == 19) && (gen_col == 0 || gen_col == 31))
						  maze_memory[{gen_row, gen_col}] <= WALL_CROSS;
                else if (gen_row == 0 || gen_row == 19)
                    maze_memory[{gen_row, gen_col}] <= WALL_H;
                else if (gen_col == 0 || gen_col == 31)
                    maze_memory[{gen_row, gen_col}] <= WALL_V;
                if (gen_col < 31)
                    gen_col <= gen_col + 1'b1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1'b1;
                    else
								gen_row <= 5'd0;
                end
            end
				SELECT_SPAWN: begin
					 spawn_row <= (lfsr[6:2] % 15) + 5'd2;
					 spawn_col <= (lfsr[11:7] % 26) + 5'd2;
				end
            RESERVE_LOCATIONS: begin
                maze_memory[{spawn_row, spawn_col}] <= PLAYER_SPAWN;
                path_memory[{spawn_row, spawn_col}] <= 1'b1;
                visited_memory[{spawn_row, spawn_col}] <= 1'b1;
					 visited_memory[{spawn_row, spawn_col} + 10'd33] <= 1'b1;
                path_row <= spawn_row + 5'd1;
                path_col <= spawn_col + 5'd1;
                path_stack[0] <= {spawn_row, spawn_col} + 10'd33;
                stack_pointer <= 10'd0;
                path_found <= 1'b0;
            end
            GENERATE_EXIT: begin
					 exit_side <= lfsr[1:0];
                case (lfsr[1:0])
                    2'b00: begin
                        exit_row <= 5'd0;
                        exit_col <= (lfsr[6:2] % 29) + 5'd1;
                    end
                    2'b01: begin
                        exit_row <= 5'd19;
                        exit_col <= (lfsr[6:2] % 29) + 5'd1;
                    end
                    2'b10: begin
                        exit_row <= (lfsr[6:2] % 17) + 5'd1;
                        exit_col <= 5'd0;
                    end
                    2'b11: begin
                        exit_row <= (lfsr[6:2] % 17) + 5'd1;
                        exit_col <= 5'd31;
                    end
                endcase
            end
            MAKE_EXIT: begin
                maze_memory[{exit_row, exit_col}] <= EXIT;
					 if (exit_side == 2'b00 || exit_side == 2'b01)
                    maze_memory[{exit_row, exit_col + 5'd1}] <= EXIT;

                else
                    maze_memory[{exit_row + 5'd1, exit_col}] <= EXIT;
            end
            CREATE_PATH: begin
                if (found_neighbor) begin
                    path_row <= next_row;
                    path_col <= next_col;
                    visited_memory[next_address] <= 1'b1;
                    path_stack[stack_pointer + 1'b1] <= next_address;
                    stack_pointer <= stack_pointer + 1'b1;
                    if ((exit_side == 2'b00 && next_row == 5'd0 &&
                            (next_col == exit_col || next_col == exit_col + 5'd1)) ||
                        (exit_side == 2'b01 && next_row == 5'd18 &&
                            (next_col == exit_col || next_col == exit_col + 5'd1)) ||
                        (exit_side == 2'b10 && next_col == 5'd0 &&
                            (next_row == exit_row || next_row == exit_row + 5'd1)) ||
                        (exit_side == 2'b11 && next_col == 5'd30 &&
                            (next_row == exit_row || next_row == exit_row + 5'd1))) begin
                        path_found <= 1'b1;
                        mark_index <= 10'd0;
                    end
                end
                else if (stack_pointer > 0) begin
                    stack_pointer <= stack_pointer - 1'b1;
                    path_row <= path_stack[stack_pointer - 1'b1][9:5];
                    path_col <= path_stack[stack_pointer - 1'b1][4:0];
                end
            end
            MARK_PATH: begin
                path_memory[path_stack[mark_index]] <= 1'b1;
                if (mark_index < stack_pointer)
                    mark_index <= mark_index + 1'b1;
                else begin
                    gen_row <= 5'd0;
                    gen_col <= 5'd0;
                end
            end
            GENERATE_WALLS: begin
                if (wall_h_here || wall_v_here)
                    maze_memory[{gen_row, gen_col}] <= new_cell;
                if (gen_col < 31)
                    gen_col <= gen_col + 1'b1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1'b1;
                    else begin
                        gen_row <= 5'd0;
                        gen_col <= 5'd0;
                    end
                end
            end
        endcase
    end
end

assign cell_data = maze_memory[{read_row, read_col}];
assign generation_complete = (state == DONE);
endmodule
