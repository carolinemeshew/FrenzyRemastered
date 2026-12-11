module game_controls(
    input wire clk,
    input wire rst,
    input wire start_button,
    input wire player_died,
    input wire respawn_complete,
    // Pulse from the room controller: it has taken the respawn request
    input wire respawn_accepted,
    output reg game_start,
    output wire game_active,
    output reg respawn_request,
	 output reg fire,
    output reg [1:0] lives,
    output reg [1:0] screen_state,
	 output reg new_game_reset
);
    // ------------------------------------------------
    // GAME STATES
    // ------------------------------------------------
    localparam START_LOGO = 3'd0;
    localparam START_PROMPT = 3'd1;
    localparam PLAYING = 3'd2;
    localparam WAIT_RESPAWN = 3'd3;
    localparam GAME_OVER = 3'd4;
    reg [2:0] state;
    // ------------------------------------------------
    // START SCREEN TIMER
    // ------------------------------------------------
    reg [27:0] start_timer;
    localparam START_TIME = 28'd249999999;
	 reg [28:0] game_over_timer;
	 localparam [28:0] GAME_OVER_TIME = 29'd499999999;
    // ------------------------------------------------
    // BUTTON SYNCHRONIZATION
    // ------------------------------------------------
    reg button_meta;
    reg button_sync;
    reg button_sync_d;
    wire button_pressed = button_sync && !button_sync_d;
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            button_meta <= 1'b0;
            button_sync <= 1'b0;
            button_sync_d <= 1'b0;
        end
        else begin
            button_meta <= start_button;
            button_sync <= button_meta;
            button_sync_d <= button_sync;
        end
    end
    // ------------------------------------------------
    // MAIN GAME CONTROL
    // ------------------------------------------------
	 assign game_active = (state == PLAYING);
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            state <= START_LOGO;
            start_timer <= 0;
            game_start <= 0;
            respawn_request <= 0;
            fire <= 0;
            lives <= 2'd3;
            screen_state <= 2'd0;
				game_over_timer <= 29'd0;
				new_game_reset <= 1'b0;
        end
        else begin
            game_start <= 0;
            if (respawn_accepted)
                respawn_request <= 0;
            fire <= 0;
				new_game_reset <= 1'b0;
            case (state)
                START_LOGO: begin
                    screen_state <= 2'd0;
                    if (start_timer >= START_TIME) begin
                        start_timer <= 0;
                        state <= START_PROMPT;
                    end
                    else begin
                        start_timer <= start_timer + 1'b1;
                    end
                end
                START_PROMPT: begin
                    screen_state <= 2'd1;
                    if (button_pressed) begin
                        lives <= 2'd3;
                        game_start <= 1'b1;
                        state <= PLAYING;
                    end
                end
                // ------------------------------------
                // GAMEPLAY
                // ------------------------------------
                PLAYING: begin
                    screen_state <= 2'd3;
                    if (button_pressed && !player_died)
                        fire <= 1'b1;
                    if (player_died) begin
                        if (lives > 1) begin
                            lives <= lives - 1'b1;
                            respawn_request <= 1'b1;
                            state <= WAIT_RESPAWN;
                        end
                        else begin
                            lives <= 0;
									 game_over_timer <= 29'd0;
                            state <= GAME_OVER;
                        end
                    end
                end
                WAIT_RESPAWN: begin
                    screen_state <= 2'd3;
                    if (respawn_complete)
                        state <= PLAYING;
                end
                GAME_OVER: begin
						  screen_state <= 2'd2;
						  if (game_over_timer < 29'd499999999)
						  	   game_over_timer <= game_over_timer + 1'b1;
						  else begin
							   game_over_timer <= 29'd0;
							   start_timer <= 28'd0;
							   lives <= 2'd3;
							   new_game_reset <= 1'b1;
							   state <= START_LOGO;
						  end
					 end
                default: begin
                    state <= START_LOGO;
                    start_timer <= 0;
                end
            endcase
        end
    end
endmodule
