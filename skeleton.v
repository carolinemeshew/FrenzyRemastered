module skeleton(
	input CLOCK_50,
	input reset_n,
	
	input spawn_skeleton,
	input movement_enable,
	input [9:0] spawn_x,
	input [9:0] spawn_y,
	
	input [9:0] player_x,
	input [9:0] player_y,
	
	input move_left_allowed,
	input move_right_allowed,
	input move_up_allowed,
	input move_down_allowed,
	output reg [9:0] skeleton_x,
	output reg [9:0] skeleton_y,
	output reg moving,
	
	output reg [9:0] next_x,
	output reg [9:0] next_y
);
	reg [19:0] move_counter;
	reg [9:0] horizontal_distance;
	reg [9:0] vertical_distance;
	always @(*)
	begin
		if(player_x >= skeleton_x)
			horizontal_distance = player_x - skeleton_x;
		else
			horizontal_distance = skeleton_x - player_x;
			
		if(player_y >= skeleton_y)
			vertical_distance = player_y - skeleton_y;
		else
			vertical_distance = skeleton_y - player_y;
	end
	
	always @(*)
	begin
		next_x = skeleton_x;
		next_y = skeleton_y;
		
		if(horizontal_distance >= vertical_distance)
		begin
			if((player_x < skeleton_x) && move_left_allowed)
				next_x = skeleton_x - 10'd2;
			else if((player_x > skeleton_x) && move_right_allowed)
				next_x = skeleton_x + 10'd2;
			else if((player_y < skeleton_y) && move_up_allowed)
				next_y = skeleton_y - 10'd2;
			else if((player_y > skeleton_y) && move_down_allowed)
				next_y = skeleton_y + 10'd2;
		end
		else
		begin
			if((player_y < skeleton_y) && move_up_allowed)
				next_y = skeleton_y - 10'd2;
			else if((player_y > skeleton_y) && move_down_allowed)
				next_y = skeleton_y + 10'd2;
			else if((player_x < skeleton_x) && move_left_allowed)
				next_x = skeleton_x - 10'd2;
			else if((player_x > skeleton_x) && move_right_allowed)
				next_x = skeleton_x + 10'd2;
		end
	end
	
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		 if(!reset_n)
		 begin
			  skeleton_x <= 10'd0;
			  skeleton_y <= 10'd0;
			  move_counter <= 20'd0;
			  moving <= 1'b0;
		 end
		 else if(spawn_skeleton)
		 begin
			  skeleton_x <= spawn_x;
			  skeleton_y <= spawn_y;
			  move_counter <= 20'd0;
			  moving <= 1'b0;
		 end
		 else if(movement_enable)
		 begin
			  if(move_counter == 20'd999999)
			  begin
					move_counter <= 20'd0;

					if((next_x != skeleton_x) || (next_y != skeleton_y))
					begin
						 skeleton_x <= next_x;
						 skeleton_y <= next_y;
						 moving <= 1'b1;
					end
					else
					begin
						 moving <= 1'b0;
					end
			  end
			  else
			  begin
					move_counter <= move_counter + 1'b1;
			  end
		 end
		 else
		 begin
			  move_counter <= 20'd0;
			  moving <= 1'b0;
		 end
	end
endmodule