module wall_collision(
	input wire clk,
	input wire reset_n,
	input wire maze_ready,
   input wire [575:0] collision_map,
	// Player movement
	input wire [9:0] player_x,
	input wire [9:0] player_y,
   input wire [9:0] player_next_x,
   input wire [9:0] player_next_y,
   output reg player_x_movement_allowed,
	output reg player_y_movement_allowed,
	// Enemy data
   input wire [17:0] enemy_active,
	input wire [179:0] enemy_x,
	input wire [179:0] enemy_y,
   input wire [179:0] enemy_next_x,
   input wire [179:0] enemy_next_y,
   input wire [143:0] enemy_width,
   input wire [143:0] enemy_height,
	// Robot movement
   output reg [17:0] robot_movement_allowed,
	// Skeleton and Tank movement
	output reg [17:0] enemy_move_left_allowed,
   output reg [17:0] enemy_move_right_allowed,
   output reg [17:0] enemy_move_up_allowed,
   output reg [17:0] enemy_move_down_allowed
);

   // floor(v / 36) for 0 <= v <= 431 without a divider.
   // (v * 1821) >> 16 equals v / 36 for every v in 0..511.
   function [3:0] div36;
       input [8:0] v;
       reg [19:0] p;
       begin
           p = v * 11'd1821;
           div36 = p[19:16];
       end
   endfunction
   // Returns 1 when the proposed hitbox is blocked
   // enemy_mode = 1 also treats exit cells as blocked
   function box_blocked;
       input [9:0] box_x;
       input [9:0] box_y;
       input [7:0] box_w;
       input [7:0] box_h;
       input enemy_mode;
       input [575:0] map_bits;
       integer left_edge;
		 integer right_edge;
		 integer top_edge;
		 integer bottom_edge;
       integer first_col;
		 integer last_col;
		 integer first_row;
		 integer last_row;
       integer row_offset;
		 integer col_offset;
		 integer check_row;
		 integer check_col;
       integer cell_index;
		 integer cell_left;
		 integer cell_top;
		 integer wall_x;
		 integer wall_y;
       reg [3:0] cell_value;
       reg blocked;
       begin
			  // Default values for all temporary variables
			  blocked = 1'b0;
			  left_edge = 0;
			  right_edge = 0;
			  top_edge = 0;
			  bottom_edge = 0;
			  first_col = 0;
			  last_col = 0;
			  first_row = 0;
			  last_row = 0;
			  row_offset = 0;
			  col_offset = 0;
			  check_row = 0;
			  check_col = 0;
			  cell_index = 0;
			  cell_left = 0;
			  cell_top = 0;
			  wall_x = 0;
			  wall_y = 0;
			  cell_value = 4'b0000;
			  
			  left_edge = box_x;
           top_edge = box_y;
           right_edge = box_x + box_w - 1;
           bottom_edge = box_y + box_h - 1;
           // The complete hitbox must remain inside the maze rectangle
           if ((box_w == 0) || (box_h == 0) || (left_edge < 104) || (right_edge >= 536) || (top_edge < 24) || (bottom_edge >= 456)) begin
               blocked = 1'b1;
           end
           else begin
               first_col = div36(left_edge - 104);
               last_col  = div36(right_edge - 104);
               first_row = div36(top_edge - 24);
               last_row  = div36(bottom_edge - 24);
               // Supported hitboxes are smaller than one cell, so at most
               // two rows and two columns can be overlapped
               for (row_offset = 0; row_offset < 2; row_offset = row_offset + 1) begin
                   for (col_offset = 0; col_offset < 2; col_offset = col_offset + 1) begin
                       check_row = first_row + row_offset;
                       check_col = first_col + col_offset;
                       if ((check_row <= last_row) && (check_col <= last_col) && (check_row >= 0) && (check_row < 12) && (check_col >= 0) && (check_col < 12)) begin
                           cell_index = check_row * 12 + check_col;
                           cell_value = map_bits[cell_index * 4 +: 4];
                           cell_left = 104 + check_col * 36;
                           cell_top  = 24 + check_row * 36;
                           // Enemies cannot enter any exit cell
                           if (enemy_mode && ((cell_value == 4'b0011) || (cell_value == 4'b1000) || (cell_value == 4'b1001))) begin
                               if ((right_edge >= cell_left) && (left_edge <= cell_left + 35) && (bottom_edge >= cell_top) && (top_edge <= cell_top + 35))
                                   blocked = 1'b1;
                           end
                           // Horizontal wall 
                           if ((cell_value == 4'b0001) || (cell_value == 4'b0110) || (cell_value == 4'b1010) || (cell_value == 4'b0101)) begin
                               wall_y = (check_row == 11) ? cell_top + 31 : cell_top;
                               if ((right_edge >= cell_left) && (left_edge <= cell_left + 35) && (bottom_edge >= wall_y) && (top_edge <= wall_y + 4))
                                   blocked = 1'b1;
                           end
                           // Vertical wall 
                           if ((cell_value == 4'b0010) || (cell_value == 4'b0111) || (cell_value == 4'b1011) || (cell_value == 4'b0101)) begin
                               wall_x = (check_col == 11) ? cell_left + 31 : cell_left;
                               if ((bottom_edge >= cell_top) && (top_edge <= cell_top + 35) && (right_edge >= wall_x) && (left_edge <= wall_x + 4))
                                   blocked = 1'b1;
                           end
                       end
                   end
               end
           end
           box_blocked = blocked;
       end
   endfunction
   // ------------------------------------------------------------
   // Player: checked every clock (only 2 copies of box_blocked).
   // The results are registered. The player only moves every 1,000,000
   // clocks, so one clock of latency is invisible, and the long path
   // player_x -> next_x -> box_blocked now ends in a flip-flop instead of
   // running on into the player position registers.
   // ------------------------------------------------------------
	always @(posedge clk or negedge reset_n) begin
		 if (!reset_n) begin
			  player_x_movement_allowed <= 1'b0;
			  player_y_movement_allowed <= 1'b0;
		 end
		 else begin
			  player_x_movement_allowed <= maze_ready && !box_blocked(player_next_x, player_y, 8'd12, 8'd24, 1'b0, collision_map);
			  player_y_movement_allowed <= maze_ready && !box_blocked(player_x, player_next_y, 8'd12, 8'd24, 1'b0, collision_map);
		 end
	end
   // ------------------------------------------------------------
   // Enemies: time-multiplexed, one enemy and one direction per clock.
   // Robots only move once every 1,000,000 clocks, so refreshing
   // each enemy's answers every 72 clocks is effectively instant,
   // and only ONE directional copy of box_blocked is built.
   //
   // Two pipeline stages so the enemy select / candidate-position logic
   // and the box_blocked logic are not chained in a single clock:
   //   A: pick the enemy + direction, build the candidate boxes (registered)
   //   B: run box_blocked on the registered boxes and store the answers
   // ------------------------------------------------------------
   reg [4:0] enemy_scan;
   reg [1:0] direction_scan;
   reg [9:0] sel_x;
   reg [9:0] sel_y;
   reg [9:0] candidate_x;
   reg [9:0] candidate_y;
   // Create the candidate position for the direction being scanned
   always @(*) begin
       sel_x = enemy_x[enemy_scan * 10 +: 10];
       sel_y = enemy_y[enemy_scan * 10 +: 10];
       candidate_x = sel_x;
       candidate_y = sel_y;
       case (direction_scan)
           2'b00: candidate_x = sel_x - 10'd2;
           2'b01: candidate_x = sel_x + 10'd2;
           2'b10: candidate_y = sel_y - 10'd2;
           2'b11: candidate_y = sel_y + 10'd2;
           default: begin
               candidate_x = sel_x;
               candidate_y = sel_y;
           end
       endcase
   end
   // Stage A registers
   reg a_valid;
   reg [4:0] a_enemy;
   reg [1:0] a_dir;
   reg [9:0] a_next_x;
   reg [9:0] a_next_y;
   reg [9:0] a_cand_x;
   reg [9:0] a_cand_y;
   reg [7:0] a_w;
   reg [7:0] a_h;
   always @(posedge clk or negedge reset_n) begin
       if (!reset_n) begin
           enemy_scan <= 5'd0;
           direction_scan <= 2'b00;
           a_valid <= 1'b0;
           a_enemy <= 5'd0;
           a_dir <= 2'b00;
           a_next_x <= 10'd0;
           a_next_y <= 10'd0;
           a_cand_x <= 10'd0;
           a_cand_y <= 10'd0;
           a_w <= 8'd0;
           a_h <= 8'd0;
       end
       else begin
           a_valid <= maze_ready && enemy_active[enemy_scan];
           a_enemy <= enemy_scan;
           a_dir <= direction_scan;
           a_next_x <= enemy_next_x[enemy_scan * 10 +: 10];
           a_next_y <= enemy_next_y[enemy_scan * 10 +: 10];
           a_cand_x <= candidate_x;
           a_cand_y <= candidate_y;
           a_w <= enemy_width[enemy_scan * 8 +: 8];
           a_h <= enemy_height[enemy_scan * 8 +: 8];
           // Advance to the next direction, then the next enemy
           if (direction_scan == 2'b11) begin
               direction_scan <= 2'b00;
               if (enemy_scan == 5'd17)
                   enemy_scan <= 5'd0;
               else
                   enemy_scan <= enemy_scan + 5'd1;
           end
           else begin
               direction_scan <= direction_scan + 2'd1;
           end
       end
   end
   // Stage B: existing proposed-position check for robots
   reg enemy_result;
   always @(*) begin
       enemy_result = 1'b0;
       if (a_valid)
           enemy_result = !box_blocked(a_next_x, a_next_y, a_w, a_h, 1'b1, collision_map);
   end
   // Stage B: check the candidate position for the scanned direction
   reg directional_result;
   always @(*) begin
       directional_result = 1'b0;
       if (a_valid)
           directional_result = !box_blocked(a_cand_x, a_cand_y, a_w, a_h, 1'b1, collision_map);
   end
   // Store the permissions for each enemy
   always @(posedge clk or negedge reset_n) begin
       if (!reset_n) begin
           robot_movement_allowed <= 18'b0;
           enemy_move_left_allowed <= 18'b0;
           enemy_move_right_allowed <= 18'b0;
           enemy_move_up_allowed <= 18'b0;
           enemy_move_down_allowed <= 18'b0;
       end
       else begin
           // Preserve the existing proposed-position permission
           robot_movement_allowed[a_enemy] <= enemy_result;
           // Store the permission for the selected direction
           case (a_dir)
               2'b00: enemy_move_left_allowed[a_enemy] <= directional_result;
               2'b01: enemy_move_right_allowed[a_enemy] <= directional_result;
               2'b10: enemy_move_up_allowed[a_enemy] <= directional_result;
               2'b11: enemy_move_down_allowed[a_enemy] <= directional_result;
               default: begin
                   enemy_move_left_allowed[a_enemy] <= 1'b0;
                   enemy_move_right_allowed[a_enemy] <= 1'b0;
                   enemy_move_up_allowed[a_enemy] <= 1'b0;
                   enemy_move_down_allowed[a_enemy] <= 1'b0;
               end
           endcase
       end
   end
endmodule
