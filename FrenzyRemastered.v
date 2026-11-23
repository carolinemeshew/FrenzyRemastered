module FrenzyRemastered(
    input CLOCK_50,
    input [3:0] KEY,
    input [9:0] SW,
    // UART joystick connection
	 input joystick_uart_rx,
    // VGA connections
    output [7:0] VGA_R,
    output [7:0] VGA_G,
    output [7:0] VGA_B,
    output VGA_HS,
    output VGA_VS,
    output VGA_BLANK_N,
    output VGA_SYNC_N,
    output VGA_CLK
);
	wire [9:0] pixel_x;
	wire [9:0] pixel_y;
	wire display_active;
	wire [4:0] read_row;
	wire [4:0] read_col;
	wire [3:0] cell_data;
	wire generation_complete;
	wire [9:0] player_x;
	wire [9:0] player_y;
	wire moving;
	wire facing_right;
	wire [3:0] player_frame;
	wire [9:0] spawn_x;
	wire [9:0] spawn_y;
	reg new_room;
	reg spawn_player;
	reg movement_enable;
	reg key2_previous;
	reg game_started;
	reg [1:0] room_number;
	wire exit_reached;
	// Room progression states
	localparam WAIT_START    = 3'd0;
	localparam WAIT_GEN_LOW  = 3'd1;
	localparam WAIT_GEN_HIGH = 3'd2;
	localparam PLAYING       = 3'd3;
	localparam FINISHED      = 3'd4;
	reg [2:0] room_state;
	// ------------------------------------------------
	// Room progression and player control
	// ------------------------------------------------
	always @(posedge CLOCK_50 or negedge KEY[0]) begin
		if (!KEY[0]) begin
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			movement_enable <= 1'b0;
			key2_previous <= 1'b1;
			room_number <= 2'd0;
			room_state <= WAIT_START;
		end
		else begin
		// Default control signals
			new_room <= 1'b0;
			spawn_player <= 1'b0;
			key2_previous <= KEY[2];
			case (room_state)
				WAIT_START: begin
				movement_enable <= 1'b0;
				if (key2_previous && !KEY[2]) begin
					room_number <= 2'd1;
					new_room <= 1'b1;
					room_state <= WAIT_GEN_LOW;
					end
				end
				WAIT_GEN_LOW: begin
					if (!generation_complete)
						room_state <= WAIT_GEN_HIGH;
				end
				WAIT_GEN_HIGH: begin
					if (generation_complete) begin
						spawn_player <= 1'b1;
						movement_enable <= 1'b1;
							room_state <= PLAYING;
					end
				end
				PLAYING: begin
					if (exit_reached) begin
						movement_enable <= 1'b0;
						if (room_number < 2'd3) begin
							room_number <= room_number + 1'b1;
							new_room <= 1'b1;
							room_state <= WAIT_GEN_LOW;
						end
						else begin
							room_state <= FINISHED;
						end
					end
				end
				FINISHED: begin
					movement_enable <= 1'b0;
				end
				default: begin
					room_state <= WAIT_START;
					movement_enable <= 1'b0;
				end
			endcase
		end
	end
	
	// UART Joystick Receiver
	joystick_uart JOYSTICK(
		 .CLOCK_50(CLOCK_50),
		 .reset_n(KEY[0]),
		 .uart_rx(joystick_uart_rx),
		 .joystick_x(joystick_x),
		 .joystick_y(joystick_y),
		 .joystick_valid(joystick_valid)
	);
	
	
		 vga_controller VGA(.clk(CLOCK_50), .rst(KEY[0]), .pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_BLANK_N(VGA_BLANK_N),
	 .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK));
	 
		 maze MAZE(.clk(CLOCK_50), .rst(KEY[0]), .new_room(new_room), .read_row(read_row), .read_col(read_col), .cell_data(cell_data), .generation_complete(generation_complete), .spawn_x(spawn_x),
	 .spawn_y(spawn_y), .player_x(player_x), .player_y(player_y), .exit_reached(exit_reached));
	 
		 player PLAYER(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .spawn_player(spawn_player), .movement_enable(movement_enable), .spawn_x(spawn_x), .spawn_y(spawn_y),
	 .joystick_x_uart(joystick_x), .joystick_y_uart(joystick_y), .joystick_valid(joystick_valid),
    .player_x(player_x), .player_y(player_y), .moving(moving), .facing_right(facing_right), .debug_joystick_x(debug_joystick_x), .debug_joystick_y(debug_joystick_y));
	 
		 player_animation ANIMATION(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .moving(moving), .facing_right(facing_right), .shooting(1'b0), .frame_select(player_frame));
	
		 maze_renderer RENDERER(.pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), .cell_data(cell_data), .read_row(read_row), .read_col(read_col), .player_x(player_x),
	.player_y(player_y), .player_frame(player_frame), .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B));
endmodule