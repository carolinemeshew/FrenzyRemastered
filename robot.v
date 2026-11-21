module robot(
	//Timing Behaviors
	input CLOCK_50,
	input reset_n,
	
	// Player screen coordinates
    output reg [9:0] robot_x,
    output reg [9:0] robot_y
);

	//Direction Definitions
	localparam ROBOT_UP = 2'b00;
	localparam ROBOT_DOWN = 2'b01;
	localparam ROBOT_LEFT = 2'b10;
	localparam ROBOT_RIGHT = 2'b11;
	
	//Current Direction
	reg [1:0] direction;
	
	//LFSR Random Direction Generator
	reg [3:0] rand;
	always @ (posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n)
		begin
			//Initial Random Value
			rand <= 4'b1011;
		end
		else
		begin
			//shifts rand by using the bottom 2 digits
			// and XOR to calculate a new set
			rand <= {rand[2:0], rand[3] ^ rand[2]};
		end
	end
	
	//Movement timer (Smooth Movement)
	reg [19:0] move_counter;
	always @(posedge CLOCK_50 or negedge reset_n) begin
		 if (!reset_n) 
		 begin
			  //Resets move counter
			  move_counter <= 20'd0;
		 end
		 else 
		 begin
			  //Resets if counter is maxed out
			  if (move_counter == 20'd999999) begin
					move_counter <= 20'd0;
			  end
			  else 
			  begin
					//increments move counter to move robot
					move_counter <= move_counter + 1'b1;
			  end
		 end
	end
	
	//Direction Counter
	reg [3:0] direction_counter;
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n)
		begin
			//Initial position
			robot_x <= 10'd160;
			robot_y <= 10'd120;
	
			//Initial Direction
			direction <= ROBOT_RIGHT;
			
			//Direction COunter Reset
			direction_counter <= 4'd0;
		end
		else if(move_counter == 20'd999999)
		begin
			//Movement cases for directions
			case(direction)
				ROBOT_UP:
					robot_y <= robot_y - 10'd2;
				
				ROBOT_DOWN:
					robot_y <= robot_y + 10'd2;
				
				ROBOT_LEFT:
					robot_x <= robot_x - 10'd2;
				
				ROBOT_RIGHT:
					robot_x <= robot_x + 10'd2;
			endcase
	
			if(direction_counter == 4'd7)
			begin
				//resets direction counter
				direction_counter <= 4'd0;
				
				//New direction chooser
				case(rand[1:0])
					2'b00: direction <= ROBOT_UP;
					2'b01: direction <= ROBOT_DOWN;
					2'b10: direction <= ROBOT_LEFT;
					2'b11: direction <= ROBOT_RIGHT;
				endcase
			end
			else
			begin
				direction_counter <= direction_counter + 1'b1;
			end
		end
	end	
endmodule