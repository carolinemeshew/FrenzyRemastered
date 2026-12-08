module vga_controller(
	input clk,
	input rst,
	output reg [9:0] pixel_x,
	output reg [9:0] pixel_y,
	output reg display_active,
	output reg VGA_HS,
	output reg VGA_VS,
	output wire VGA_BLANK_N,
	output wire VGA_SYNC_N,
	output wire VGA_CLK
);
	reg [9:0] h_count; // keeps track of horizontal pixel position
	reg [9:0] v_count; // keeps track of vertical pixel position
	reg pixel_clk; // two board clock cycles is equal to one pixel clock cycle
	always @(posedge clk or negedge rst) begin
		if (!rst) 
			pixel_clk <= 1'b0;
		else
			pixel_clk <= ~ pixel_clk;
	end
	assign VGA_CLK = pixel_clk;
	always @(posedge pixel_clk or negedge rst) begin
		if (!rst) begin
			h_count <= 10'd0;
			v_count <= 10'd0;
		end
		else begin
			if (h_count == 799) begin
				h_count <= 10'd0; // reset counter to 0 to start a new horizontal line
				if (v_count == 524)
					v_count <= 10'd0; // reset counter to 0 once the entire frame has been completed
				else
					v_count <= v_count + 10'd1;
			end
			else
				h_count <= h_count + 10'd1;
		end
	end
	always @(*) begin
		if (h_count >= 656 && h_count <= 751) // horizontal sync pulse
			VGA_HS = 1'b0;
		else
			VGA_HS = 1'b1;
		if (v_count >= 490 && v_count <= 491) // veritcal sync pulse
			VGA_VS = 1'b0;
		else
			VGA_VS = 1'b1;
	end
	always @(*) begin
		pixel_x = h_count;
		pixel_y = v_count;
		if (h_count < 640 && v_count < 480) begin // inside of screen area
			display_active = 1'b1;
		end
		else begin // outside of screen area
			display_active = 1'b0;
		end
	end
	assign VGA_BLANK_N = display_active;
	assign VGA_SYNC_N = 1'b0;	
endmodule