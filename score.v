module score(
	input clk,
	input rst,
	input enemy_defeated,
	input level_up,
	input [9:0] pixel_x, 
	input [9:0] pixel_y,
	input [1:0] lives, 
	input display_active, 
	output pixel_active,
	output wire [7:0] VGA_R, 
	output wire [7:0] VGA_G, 
	output wire [7:0] VGA_B
);
// Additional Features: Points for additional enemy types


endmodule