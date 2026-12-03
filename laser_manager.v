module laser_manager(
	input CLOCK_50,
	input reset_n,
	
	//Laser Creation
	input fire,
	input [9:0] start_x,
	input [9:0] start_y,
	input [3:0] direction,
	
	//Laser Move
	//Total laser instances
	output wire [127:0] laser_active,
	//Bit designations for all 128 lasers
	output wire [1279:0] laser_x_pos,
	output wire [1279:0] laser_y_pos
);

	//Laser Spawns ([0:127] is an array for all 128 lasers)
	reg [127:0] laser_spawn;
	reg [9:0] laser_start_x [0:127];
	reg [9:0] laser_start_y [0:127];
	
	//Laser Direction & Tracking
	reg [3:0] laser_direction [0:127];
	reg found_slot;
	reg [6:0] free_slot;
	
	integer i;
	
	//Searches through laser slots and selects first available
	always @(*)
	begin
		found_slot = 1'b0;
		free_slot = 7'd0;
		
		for(i = 0; i < 128; i= i + 1)
		begin
			if(!laser_active[i] && !laser_spawn[i] && !found_slot)
			begin
				found_slot = 1'b1;
				free_slot = i;
			end
		end
	end
	
	//Resets laser storage, checks if a laser can be fired,
	//and loads a laser into the open slot
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n)
		begin
			laser_spawn <= 128'd0;
		end
		else
		begin
			laser_spawn <= 128'd0;
			
			if(fire && found_slot)
			begin
				laser_spawn[free_slot] <= 1'b1;
				laser_start_x[free_slot] <= start_x;
				laser_start_y[free_slot] <= start_y;
				laser_direction[free_slot] <= direction;
			end
		end
	end
	
	// Verilog Generate Loop
	//Not something we have done in class, basically a special for loop that allows us to
	//mass generate instances of a module (laser)
	genvar j;
	
	generate
		for(j = 0; j < 128; j = j + 1) begin: LASER_ARRAY
			laser LASER(
				.CLOCK_50(CLOCK_50),
				.reset_n(reset_n),
				.spawn(laser_spawn[j]),
				.start_x(laser_start_x[j]),
				.start_y(laser_start_y[j]),
				.direction(laser_direction[j]),
				//[k*10 +: 10] gives us the starting bit and selects the next 10 bits out of
				//the laser position wires b/c each laser needs 10 bits. This allows us to
				//draw directly out of one giant bit well instead of 128 small ones
				.laser_x(laser_x_pos[j*10 +: 10]),
				.laser_y(laser_y_pos[j*10 +: 10]),
				.active(laser_active[j])
			);
		end
	endgenerate
endmodule