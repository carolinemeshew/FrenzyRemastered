module FrenzyRemastered(
    input CLOCK_50,
    input [3:0] KEY,
    input [9:0] SW,
    output [7:0] VGA_R,
    output [7:0] VGA_G,
    output [7:0] VGA_B,
    output VGA_HS,
    output VGA_VS,
    output VGA_BLANK_N,
    output VGA_SYNC_N,
    output VGA_CLK
);

// Testing vga_controller, maze, and maze_renderer
wire [9:0] pixel_x;
wire [9:0] pixel_y;
wire display_active;
wire [4:0] read_row;
wire [4:0] read_col;
wire [2:0] cell_data;
wire generation_complete;
reg new_room;
reg sw0_previous;

always @(posedge CLOCK_50 or negedge KEY[0]) begin
    if (!KEY[0]) begin
        new_room <= 1'b0;
        sw0_previous <= 1'b0;
    end
    else begin
        sw0_previous <= SW[0];

        if (SW[0] && !sw0_previous)
            new_room <= 1'b1;
        else
            new_room <= 1'b0;
    end
end

vga_controller VGA(.clk(CLOCK_50), .rst(KEY[0]), .pixel_x(pixel_x), .pixel_y(pixel_y),
						 .display_active(display_active), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), 
						 .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK));
maze MAZE(.clk(CLOCK_50), .rst(KEY[0]), .new_room(new_room), .read_row(read_row),
			 .read_col(read_col), .cell_data(cell_data), .generation_complete(generation_complete));

maze_renderer RENDERER(.pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active),
							  .cell_data(cell_data), .read_row(read_row), .read_col(read_col), 
							  .VGA_R(VGA_R),.VGA_G(VGA_G), .VGA_B(VGA_B));
endmodule