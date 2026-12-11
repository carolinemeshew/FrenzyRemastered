module crazy_otto(
	input CLOCK_50,
	input reset_n,
	
	input spawn_otto,
	input movement_enable,
	input [9:0] spawn_x,
	input [9:0] spawn_y,
	input [9:0] player_x,
	input [9:0] player_y,
	
	input hit_otto,
	input border_left_allowed,
	input border_right_allowed,
	input border_up_allowed,
	input border_down_allowed,
	
	output reg [9:0] otto_x,
	output reg [9:0] otto_y,
	output reg [9:0] next_x,
	output reg [9:0] next_y,
	
	output reg moving,
	output reg active,
	output reg stopped
);
	reg [19:0] move_counter;
	reg [19:0] move_interval;
	reg [26:0] stop_counter;
	reg [1:0] hit_counter;
	reg [9:0] horizontal_distance;
	reg [9:0] vertical_distance;
	
	wire stop_finished;
	assign stop_finished = (stop_counter == 27'd99999999);
	
	//Movement code for Otto: locks onto player coordinates and follows shortest path
	//ignoring walls
	always @(*)
	begin
		if(player_x >= otto_x)
		begin
			horizontal_distance = player_x - otto_x;
		end
		else
		begin
			horizontal_distance = otto_x - player_x;
		end
		
		if(player_y >= otto_y)
		begin
			vertical_distance = player_y - otto_y;
		end
		else
		begin
			vertical_distance = otto_y - player_y;
		end
	end
	
	always @(*)
	begin
		next_x = otto_x;
		next_y = otto_y;
		
		if(horizontal_distance >= vertical_distance)
		begin
			if((player_x < otto_x) && border_left_allowed)
			begin
				next_x = otto_x - 10'd2;
			end
			else if((player_x > otto_x) && border_right_allowed)
			begin
				next_x = otto_x +10'd2;
			end
			else if((player_y < otto_y) && border_up_allowed)
			begin
				next_y = otto_y - 10'd2;
			end
			else if((player_y > otto_y) && border_down_allowed)
			begin
				next_y = otto_y + 10'd2;
			end
		end
		else
		begin
			if((player_y < otto_y) && border_up_allowed)
			begin
				next_y = otto_y - 10'd2;
			end
			else if((player_y > otto_y) && border_down_allowed)
			begin
				next_y = otto_y + 10'd2;
			end
			else if((player_x < otto_x) && border_left_allowed)
			begin
				next_x = otto_x - 10'd2;
			end
			else if((player_x > otto_x) && border_right_allowed)
			begin
				next_x = otto_x + 10'd2;
			end
		end
	end
	
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n)
		begin
			hit_counter <= 2'd0;
			stopped <= 1'b0;
		end
		else if(spawn_otto)
		begin
			hit_counter <= 2'd0;
			stopped <= 1'b0;
		end
		else if(active && stopped && stop_finished)
		begin
			stopped <= 1'b0;
			hit_counter <= 2'd0;
		end
		else if(active && !stopped && hit_otto)
		begin
			if(hit_counter == 2'd2)
			begin
				hit_counter <= 2'd0;
				stopped <= 1'b1;
			end
			else
			begin
				hit_counter <= hit_counter + 1'b1;
			end
		end
	end
	
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n)
		begin
			otto_x <= 10'd0;
			otto_y <= 10'd0;
			move_counter <= 20'd0;
			move_interval <= 20'd999999;
			stop_counter <= 27'd0;
			
			moving <= 1'b0;
			active <= 1'b0;
		end
		else if(spawn_otto)
		begin
			otto_x <= spawn_x;
			otto_y <= spawn_y;
			
			move_counter <= 20'd0;
			move_interval <= 20'd999999;
			stop_counter <= 27'd0;
			
			moving <= 1'b0;
			active <= 1'b1;
		end
		else if(active && stopped)
		begin
			move_counter <= 20'd0;
			moving <= 1'b0;
			
			if(stop_counter == 27'd99999999)
			begin
				stop_counter <= 27'd0;
				
				if(move_interval > 20'd125000)
				begin
					move_interval <= move_interval >> 1;
				end
				else
				begin
					move_interval <= 20'd62500;
				end
			end
			else
			begin
				stop_counter <= stop_counter + 1'b1;
			end
		end
		else if(active && movement_enable)
		begin
			if(move_counter == move_interval)
			begin
				move_counter <= 20'd0;
				
				if((next_x != otto_x) || (next_y != otto_y))
				begin
					otto_x <= next_x;
					otto_y <= next_y;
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