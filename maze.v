
module maze(input clk, input rst, input new_room, input [4:0] read_row, input [4:0] read_col, output wire [1:0] cell_data, output wire generation_complete);
// Additional Features: Extended room progression, destructible wall updates

reg [1:0] maze_memory [0:639];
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
reg [4:0] exit_row;
reg [4:0] exit_col;
reg [2:0] state;
reg [2:0] next_state;
reg [15:0] lfsr;
reg path_found;
reg [9:0] path_stack [0:639];
reg [9:0] stack_pointer;
reg [9:0] mark_index;
reg [9:0] next_address;
reg found_neighbor;
integer i;
reg [1:0] test_direction;
parameter SPAWN_ROW = 5'd10;
parameter SPAWN_COL = 5'd2;

// Cell types
parameter EMPTY = 2'b00,
          WALL = 2'b01,
          EXIT = 2'b10,
          PLAYER_SPAWN = 2'b11;
			 
// Maze generation states
parameter IDLE = 3'b000,
          CLEAR_GRID = 3'b001,
          CREATE_BORDER = 3'b010,
          RESERVE_LOCATIONS = 3'b011,
          GENERATE_EXIT = 3'b100,
          MAKE_EXIT = 3'b101,
          CREATE_PATH = 3'b110,
          MARK_PATH = 3'b111;
parameter GENERATE_WALLS = 4'b1000,
          DONE = 4'b1001;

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
                next_state = RESERVE_LOCATIONS;
            else
                next_state = CREATE_BORDER;
        end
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
                potential_row = path_row - 1;
            2'b01: // DOWN
                potential_row = path_row + 1;
            2'b10: // LEFT
                potential_col = path_col - 1;
            2'b11: // RIGHT
                potential_col = path_col + 1;
        endcase
        if (potential_row > 0 && potential_row < 19 && potential_col > 0 && potential_col < 31 &&
            visited_memory[{potential_row, potential_col}] == 1'b0 && !found_neighbor) begin
            next_row = potential_row;
            next_col = potential_col;
            next_address = {potential_row, potential_col};
            found_neighbor = 1'b1;
        end
    end
end

always @(posedge clk or negedge rst) begin
    if (!rst) begin
        gen_row <= 5'd0;
        gen_col <= 5'd0;
        path_row <= 5'd0;
        path_col <= 5'd0;
        exit_row <= 5'd0;
        exit_col <= 5'd0;
        stack_pointer <= 10'd0;
        mark_index <= 10'd0;
        path_found <= 1'b0;
    end
    else begin
        case (state)
            CLEAR_GRID: begin
                maze_memory[{gen_row, gen_col}] <= EMPTY;
                path_memory[{gen_row, gen_col}] <= 1'b0;
                visited_memory[{gen_row, gen_col}] <= 1'b0;
                if (gen_col < 31)
                    gen_col <= gen_col + 1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1;
                    else begin
                        gen_row <= 5'd0;
                        gen_col <= 5'd0;
                    end
                end
            end
            CREATE_BORDER: begin
                if (gen_row == 0 || gen_row == 19)
                    maze_memory[{gen_row, gen_col}] <= WALL;
                else if (gen_col == 0 || gen_col == 31)
                    maze_memory[{gen_row, gen_col}] <= WALL;
                if (gen_col < 31)
                    gen_col <= gen_col + 1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1;
                    else begin
                        gen_row <= 5'd0;
                        gen_col <= 5'd0;
                    end
                end
            end
            RESERVE_LOCATIONS: begin
                maze_memory[{SPAWN_ROW, SPAWN_COL}] <= PLAYER_SPAWN;
                path_memory[{SPAWN_ROW, SPAWN_COL}] <= 1'b1;
                visited_memory[{SPAWN_ROW, SPAWN_COL}] <= 1'b1;
                path_row <= SPAWN_ROW;
                path_col <= SPAWN_COL;
                path_stack[0] <= {SPAWN_ROW, SPAWN_COL};
                stack_pointer <= 10'd0;
                path_found <= 1'b0;
            end
            GENERATE_EXIT: begin
                case (lfsr[1:0])
                    2'b00: begin
                        exit_row <= 5'd0;
                        exit_col <= (lfsr[6:2] % 30) + 1;
                    end
                    2'b01: begin
                        exit_row <= 5'd19;
                        exit_col <= (lfsr[6:2] % 30) + 1;
                    end
                    2'b10: begin
                        exit_row <= (lfsr[6:2] % 18) + 1;
                        exit_col <= 5'd0;
                    end
                    2'b11: begin
                        exit_row <= (lfsr[6:2] % 18) + 1;
                        exit_col <= 5'd31;
                    end
                endcase
            end
            MAKE_EXIT: begin
                maze_memory[{exit_row, exit_col}] <= EXIT;
            end
            CREATE_PATH: begin
                if (found_neighbor) begin
                    path_row <= next_row;
                    path_col <= next_col;
                    visited_memory[next_address] <= 1'b1;
                    path_stack[stack_pointer + 1'b1] <= next_address;
                    stack_pointer <= stack_pointer + 1'b1;
                    if ((next_row == exit_row && ((next_col + 1'b1 == exit_col) ||
                        (next_col == exit_col + 1'b1))) || (next_col == exit_col &&
                       ((next_row + 1'b1 == exit_row) || (next_row == exit_row + 1'b1)))
                    ) begin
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
                if (gen_row > 0 &&
                    gen_row < 19 &&
                    gen_col > 0 &&
                    gen_col < 31 &&
                    maze_memory[{gen_row, gen_col}] == EMPTY &&
                    path_memory[{gen_row, gen_col}] == 1'b0
                ) begin
                    if (lfsr[7:0] < 8'd40)
                        maze_memory[{gen_row, gen_col}] <= WALL;
                end
                if (gen_col < 31)
                    gen_col <= gen_col + 1;
                else begin
                    gen_col <= 5'd0;
                    if (gen_row < 19)
                        gen_row <= gen_row + 1;
                    else begin
                        gen_row <= 5'd0;
                        gen_col <= 5'd0;
                    end
                end
            end
            DONE: begin
                if (new_room)
						  next_state = CLEAR_GRID;
					 else
						  next_state = DONE;
								end
        endcase
    end
end
assign cell_data = maze_memory[{read_row, read_col}];
assign generation_complete = (state == DONE);
endmodule
