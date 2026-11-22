module FrenzyRemastered(
    input CLOCK_50,
    input [3:0] KEY,
    input [9:0] SW,
    // ADC joystick connections
    output ADC_CONVST,
    output ADC_SCK,
    output ADC_SDI,
    input ADC_SDO,
	 output [9:0] LEDR,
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
	 
	 //Joystick Debug
	 wire [11:0] debug_joystick_x;
	 wire [11:0] debug_joystick_y;
	 assign LEDR[9:0] = debug_joystick_x[11:2];
	 
	 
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
    // ------------------------------------------------
    // Room progression and player control
    // ------------------------------------------------
    always @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) begin
            new_room <= 1'b0;
            spawn_player <= 1'b0;
            movement_enable <= 1'b0;
            key2_previous <= 1'b1;
            game_started <= 1'b0;
            room_number <= 2'd0;
        end
        else begin
            new_room <= 1'b0;
            spawn_player <= 1'b0;
            key2_previous <= KEY[2];
            // Start Room 1 only once
            if (!game_started && key2_previous && !KEY[2]) begin
                game_started <= 1'b1;
                room_number <= 2'd1;
                new_room <= 1'b1;
                movement_enable <= 1'b0;
            end
            // Automatically start the next room
            else if (game_started && generation_complete && exit_reached && room_number < 2'd3) begin
                room_number <= room_number + 1'b1;
                new_room <= 1'b1;
                movement_enable <= 1'b0;
            end
            // Place player when the newly generated room is ready
            else if (game_started && generation_complete && !movement_enable) begin
                spawn_player <= 1'b1;
                movement_enable <= 1'b1;
            end
        end
    end
    vga_controller VGA(.clk(CLOCK_50), .rst(KEY[0]), .pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_BLANK_N(VGA_BLANK_N),
							  .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK));
    maze MAZE(.clk(CLOCK_50), .rst(KEY[0]), .new_room(new_room), .read_row(read_row), .read_col(read_col), .cell_data(cell_data), .generation_complete(generation_complete), .spawn_x(spawn_x),
				  .spawn_y(spawn_y), .player_x(player_x), .player_y(player_y), .exit_reached(exit_reached));
    player PLAYER(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .spawn_player(spawn_player), .movement_enable(movement_enable), .spawn_x(spawn_x), .spawn_y(spawn_y), .ADC_CONVST(ADC_CONVST),
						.ADC_SCK(ADC_SCK), .ADC_SDI(ADC_SDI), .ADC_SDO(ADC_SDO), .player_x(player_x), .player_y(player_y), .moving(moving), .facing_right(facing_right), .debug_joystick_x(debug_joystick_x), 
						.debug_joystick_y(debug_joystick_y));
	 player_animation ANIMATION(.CLOCK_50(CLOCK_50), .reset_n(KEY[0]), .moving(moving), .facing_right(facing_right), .shooting(1'b0), .frame_select(player_frame));
    maze_renderer RENDERER(.pixel_x(pixel_x), .pixel_y(pixel_y), .display_active(display_active), .cell_data(cell_data), .read_row(read_row), .read_col(read_col), .player_x(player_x),
									.player_y(player_y), .player_frame(player_frame), .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B));
endmodule