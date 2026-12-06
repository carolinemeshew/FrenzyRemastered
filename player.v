module player(
    input CLOCK_50,
    input reset_n,
    input spawn_player,
    input movement_enable,
    input [9:0] spawn_x,
    input [9:0] spawn_y,
	 input wire movement_allowed,
    // UART connections
    input [9:0] joystick_x_uart,
    input [9:0] joystick_y_uart,
    input joystick_valid,
    // Player screen coordinates
    output reg [9:0] player_x,
    output reg [9:0] player_y,
    output reg moving,
    output reg facing_right,
    output wire [11:0] debug_joystick_x,
    output wire [11:0] debug_joystick_y,
	 // Collision
	 output reg [9:0] next_x,
	 output reg [9:0] next_y 
);
    // ------------------------------------------------------------
    // Joystick readings
    // ------------------------------------------------------------
    reg [9:0] joystick_x;
    reg [9:0] joystick_y;
    assign debug_joystick_x = {2'b00, joystick_x};
    assign debug_joystick_y = {2'b00, joystick_y};
    // ------------------------------------------------------------
    // UART joystick input
    // ------------------------------------------------------------
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            joystick_x <= 10'd512;
            joystick_y <= 10'd512;
        end
        else if (joystick_valid) begin
            joystick_x <= joystick_x_uart;
            joystick_y <= joystick_y_uart;
        end
    end
    // ------------------------------------------------------------
    // Joystick movement directions
    // ------------------------------------------------------------
    wire move_left;
    wire move_right;
    wire move_up;
    wire move_down;
    assign move_left  = (joystick_x < 10'd412);
    assign move_right = (joystick_x > 10'd612);
    assign move_up    = (joystick_y < 10'd412);
    assign move_down  = (joystick_y > 10'd612);
    // ------------------------------------------------------------
    // Movement timing
    // 50 MHz clock
    // 1,000,000 cycles = approximately 20 ms
    // Player moves 2 pixels per update
    // ------------------------------------------------------------
    reg [19:0] move_counter;
    // ------------------------------------------------------------
    // Player movement and facing direction
    // ------------------------------------------------------------
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            player_x <= 10'd0;
            player_y <= 10'd0;
            move_counter <= 20'd0;
            moving <= 1'b0;
            facing_right <= 1'b1;
        end
        // Place player at the maze spawn location
        else if (spawn_player) begin
            player_x <= spawn_x;
            player_y <= spawn_y;
            move_counter <= 20'd0;
            moving <= 1'b0;
            facing_right <= 1'b1;
        end
        // Player movement is enabled
        else if (movement_enable) begin
            moving <= move_left || move_right || move_up || move_down;
            // Only horizontal movement changes facing
            if (move_left)
                facing_right <= 1'b0;
            else if (move_right)
                facing_right <= 1'b1;
            // Movement timing
            if (move_counter == 20'd999999) begin
                move_counter <= 20'd0;
                if (movement_allowed) begin
						  player_x <= next_x;
						  player_y <= next_y;
					 end
            end
            else begin
                move_counter <= move_counter + 1'b1;
            end
        end
        // Movement disabled
        else begin
            move_counter <= 20'd0;
            moving <= 1'b0;
        end
    end
	 // Calculate the player's proposed next position
	 always @(*) begin
		  next_x = player_x;
		  next_y = player_y;
		  if (move_left)
			   next_x = player_x - 10'd2;
		  else if (move_right)
			   next_x = player_x + 10'd2;
		  if (move_up)
			   next_y = player_y - 10'd2;
		  else if (move_down)
			   next_y = player_y + 10'd2;
	end
endmodule