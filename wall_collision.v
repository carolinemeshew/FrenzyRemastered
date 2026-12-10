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
               first_col = (left_edge - 104) / 36;
               last_col  = (right_edge - 104) / 36;
               first_row = (top_edge - 24) / 36;
               last_row  = (bottom_edge - 24) / 36;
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
   // Player: checked every clock (only 2 copies of box_blocked)
   // ------------------------------------------------------------
	always @(*) begin
		 player_x_movement_allowed = 1'b0;
		 player_y_movement_allowed = 1'b0;
		 if (maze_ready) begin
			  player_x_movement_allowed = !box_blocked(player_next_x, player_y, 8'd12, 8'd24, 1'b0, collision_map);
			  player_y_movement_allowed = !box_blocked( player_x, player_next_y, 8'd12, 8'd24, 1'b0, collision_map);
		 end
	end
   // ------------------------------------------------------------
   // Enemies: time-multiplexed, one enemy and one direction per clock.
   // Robots only move once every 1,000,000 clocks, so refreshing
   // each enemy's answers every 72 clocks is effectively instant,
   // and only ONE directional copy of box_blocked is built.
   // ------------------------------------------------------------
   reg [4:0] enemy_scan;
   reg [1:0] direction_scan;
   reg enemy_result;
   reg directional_result;
   reg [9:0] candidate_x;
   reg [9:0] candidate_y;
   // Existing proposed-position check for robots
   always @(*) begin
       enemy_result = 1'b0;
       if (maze_ready && enemy_active[enemy_scan]) begin
           enemy_result = !box_blocked(
													  enemy_next_x[enemy_scan * 10 +: 10],
													  enemy_next_y[enemy_scan * 10 +: 10],
													  enemy_width[enemy_scan * 8 +: 8],
													  enemy_height[enemy_scan * 8 +: 8],
													  1'b1,
													  collision_map
													);
       end
   end
   // Create the candidate position for the direction being scanned
   always @(*) begin
       candidate_x = enemy_x[enemy_scan * 10 +: 10];
       candidate_y = enemy_y[enemy_scan * 10 +: 10];
       case (direction_scan)
           2'b00: candidate_x = enemy_x[enemy_scan * 10 +: 10] - 10'd2;
           2'b01: candidate_x = enemy_x[enemy_scan * 10 +: 10] + 10'd2;
           2'b10: candidate_y = enemy_y[enemy_scan * 10 +: 10] - 10'd2;
           2'b11: candidate_y = enemy_y[enemy_scan * 10 +: 10] + 10'd2;
           default: begin
               candidate_x = enemy_x[enemy_scan * 10 +: 10];
               candidate_y = enemy_y[enemy_scan * 10 +: 10];
           end
       endcase
   end
   // Check the candidate position for the selected direction
   always @(*) begin
       directional_result = 1'b0;
       if (maze_ready && enemy_active[enemy_scan]) begin
           directional_result = !box_blocked(
															 candidate_x,
															 candidate_y,
															 enemy_width[enemy_scan * 8 +: 8],
														    enemy_height[enemy_scan * 8 +: 8],
															 1'b1,
															 collision_map
														  );
       end		
   end
   // Store the permissions for each enemy
   always @(posedge clk or negedge reset_n) begin
       if (!reset_n) begin
           enemy_scan <= 5'd0;
           direction_scan <= 2'b00;
           robot_movement_allowed <= 18'b0;
           enemy_move_left_allowed <= 18'b0;
           enemy_move_right_allowed <= 18'b0;
           enemy_move_up_allowed <= 18'b0;
           enemy_move_down_allowed <= 18'b0;
       end
       else begin
           // Preserve the existing proposed-position permission
           robot_movement_allowed[enemy_scan] <= enemy_result;
           // Store the permission for the selected direction
           case (direction_scan)
               2'b00: enemy_move_left_allowed[enemy_scan] <= directional_result;
               2'b01: enemy_move_right_allowed[enemy_scan] <= directional_result;
               2'b10: enemy_move_up_allowed[enemy_scan] <= directional_result;
               2'b11: enemy_move_down_allowed[enemy_scan] <= directional_result;
               default: begin
                   enemy_move_left_allowed[enemy_scan] <= 1'b0;
                   enemy_move_right_allowed[enemy_scan] <= 1'b0;
                   enemy_move_up_allowed[enemy_scan] <= 1'b0;
                   enemy_move_down_allowed[enemy_scan] <= 1'b0;
               end
           endcase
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
endmodule