module tank(
	input CLOCK_50,
	input reset_n,
	
	input spawn_tank,
	input movement_enable,
	input [9:0] spawn_x,
	input [9:0] spawn_y,
	
	input [9:0] player_x,
	input [9:0] player_y,
	
	input move_left_allowed,
	input move_right_allowed,
	input move_up_allowed,
	input move_down_allowed,
	
	output reg [9:0] tank_x,
	output reg [9:0] tank_y,
	output reg moving,
	
	output reg [9:0] next_x,
	output reg [9:0] next_y
);
	reg [19:0] move_counter;
	reg [9:0] horizontal_distance;
	reg [9:0] vertical_distance;
	
	always @(*)
	begin
		if(player_x >= tank_x)
			horizontal_distance = player_x - tank_x;
		else
			horizontal_distance = tank_x - player_x;
		
		if(player_y >= tank_y)
			vertical_distance = player_y - tank_y;
		else
			vertical_distance = tank_y - player_y;
	end
	
	wire retreat;
	assign retreat = (horizontal_distance <= 10'd36) && (vertical_distance <= 10'd36);
	
	assign @(*)
	begin
		next_x = tank_x;
		next_y = tank_y;
		
		if(retreat)
		begin
			if((player_y < tank_y) && move_down_allowed)
				next_y = tank_y + 10'd2;
			else if((player_y > tank_y) && move_up_allowed)
				next_y = tank_y - 10'd2;
			else if((player_x < tank_x) && move_right_allowed)
				next_x = tank_x + 10'd2;
			else if((player_x > tank_x) && move_left_allowed)
				next_x = tank_x - 10'd2;
		end
		else
		begin
			if((player_x < tank_x) && move_left_allowed)
				next_x = tank_x - 10'd2;
			else if((player_x > tank_x) && move_right_allowed)
				next_x = tank_x + 10'd2;
		end
	end
endmodule