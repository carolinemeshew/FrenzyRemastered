module laser(
	input CLOCK_50,
	input reset_n,
	input wire spawn,
   input wire kill,
	//Laser Creation
	input [9:0] start_x,
	input [9:0] start_y,
	input [3:0] direction,
	//Laser Move
	output reg [9:0] laser_x,
	output reg [9:0] laser_y,
	output reg active
);
	parameter LASER_R = 4'd0,
				 LASER_L = 4'd1,
				 LASER_U = 4'd2,
				 LASER_D = 4'd3,
				 LASER_U_R = 4'd4,
				 LASER_U_L = 4'd5,
				 LASER_D_R = 4'd6,
				 LASER_D_L = 4'd7;
	reg [19:0] move_counter;
	reg [3:0] laser_direction;
	
	//Handles calls to create lasers, move, and deactivate
	always @(posedge CLOCK_50 or negedge reset_n)
	begin
		if(!reset_n) begin
			laser_x <= 10'd0;
			laser_y <= 10'd0;
			move_counter <= 20'd0;
			active <= 1'b0;
			laser_direction <= LASER_R;
		end
		else if(spawn) begin
			laser_x <= start_x;
			laser_y <= start_y;
			move_counter <= 20'd0;
			active <= 1'b1;
			laser_direction <= direction;
		end
		else if (active && kill) begin
			active <= 1'b0;
			move_counter <= 20'd0;
		end
		else if(active)
		begin
			if(move_counter == 20'd499999) begin
				move_counter <= 20'd0;
				case(laser_direction)
					LASER_R: begin
						if(laser_x >= 10'd638)
							active <= 1'b0;
						else
							laser_x <= laser_x + 10'd2;
					end
					LASER_L: begin
						if(laser_x < 10'd2)
							active <= 1'b0;
						else
							laser_x <= laser_x - 10'd2;
					end
					LASER_U: begin
						if(laser_y < 10'd2)
							active <= 1'b0;
						else
							laser_y <= laser_y - 10'd2;
					end
					LASER_D: begin
						if(laser_y >= 10'd478)
							active <= 1'b0;
						else
							laser_y <= laser_y + 10'd2;
					end
					LASER_U_R: begin
						if(laser_x >= 10'd638 || laser_y < 10'd2)
							active <= 1'b0;
						else
						begin
							laser_x <= laser_x + 10'd2;
							laser_y <= laser_y - 10'd2;
						end
					end
					LASER_U_L: begin
						if(laser_x < 10'd2 || laser_y < 10'd2)
							active <= 1'b0;
						else
						begin
							laser_x <= laser_x - 10'd2;
							laser_y <= laser_y - 10'd2;
						end
					end
					LASER_D_R: begin
						if(laser_x >= 10'd638 || laser_y >= 10'd478)
							active <= 1'b0;
						else
						begin
							laser_x <= laser_x + 10'd2;
							laser_y <= laser_y + 10'd2;
						end
					end
					LASER_D_L: begin
						if(laser_x < 10'd2 || laser_y >= 10'd478)
							active <= 1'b0;
						else
						begin
							laser_x <= laser_x - 10'd2;
							laser_y <= laser_y + 10'd2;
						end
					end
					default:
						active <= 1'b0;
				endcase
			end
			else
				move_counter <= move_counter + 1'b1;
		end
		else
			move_counter <= 20'd0;
	end
endmodule