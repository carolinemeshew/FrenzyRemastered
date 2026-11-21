module player(
    input CLOCK_50,
    input reset_n,
	 
	 input spawn_player,
	 input movement_enable,
	 input [9:0] spawn_x,
	 input [9:0] spawn_y,

    // ADC connections
	 output reg ADC_CONVST,
	 output reg ADC_SCK,
	 output reg ADC_SDI,
	 input ADC_SDO,
    // Player screen coordinates
    output reg [9:0] player_x,
    output reg [9:0] player_y,
	 output reg moving,
	 output reg facing_right
);
		//ADC Code
		//ADC states
		parameter WAIT_SAMPLE = 2'd0,
					  CONVERT     = 2'd1,
					  TRANSFER    = 2'd2,
					  SAVE_DATA   = 2'd3;
		//ADC state register
		reg [1:0] adc_state;
		//ADC timing counters
		reg [15:0] sample_counter;
		reg [6:0] conv_counter;
		reg [4:0] sclk_divider;
		//ADC communication registers
		reg [3:0] bit_counter;
		reg [5:0] adc_config_shift;
		reg [11:0] adc_data_shift;
		//Joystick readings
		reg [11:0] joystick_x;
		reg [11:0] joystick_y;
		//ADC channel tracking
		reg next_channel;
		reg previous_channel;
		reg have_previous;
		//Configuration for Board Analog Input Port
		wire [5:0] adc_config_word;
		assign adc_config_word = next_channel ? 6'b100110 : 6'b100010;
		always @(posedge CLOCK_50 or negedge reset_n) begin
			 //State Machine Start and Declaration
			 if (!reset_n) begin
				  adc_state <= WAIT_SAMPLE;
				  sample_counter <= 16'd0;
				  conv_counter <= 7'd0;
				  sclk_divider <= 5'd0;
				  bit_counter <= 4'd0;
				  adc_config_shift <= 6'd0;
				  adc_data_shift <= 12'd0;
				  next_channel <= 1'b0;
				  previous_channel <= 1'b0;
				  have_previous <= 1'b0;
				  joystick_x <= 12'd1650;
				  joystick_y <= 12'd1650;
				  ADC_CONVST <= 1'b0;
				  ADC_SDI <= 1'b0;
				  ADC_SCK <= 1'b0;
			 end
			 else begin
				  case (adc_state)
						// STATE 1: WAIT FOR NEXT SAMPLE
						WAIT_SAMPLE: begin
							 ADC_CONVST <= 1'b0;
							 ADC_SCK <= 1'b0;
							 if (sample_counter == 16'd49999) begin
								  sample_counter <= 16'd0;
								  ADC_CONVST <= 1'b1;
								  conv_counter <= 7'd0;
								  adc_state <= CONVERT;
							 end
							 else begin
								  sample_counter <= sample_counter + 1'b1;
							 end
						end
						// STATE 2: ADC CONVERSION
						CONVERT: begin
							 if (conv_counter == 7'd99) begin
								  ADC_CONVST <= 1'b0;
								  ADC_SDI <= adc_config_word[5];
								  adc_config_shift <= adc_config_word;
								  adc_data_shift <= 12'd0;
								  bit_counter <= 4'd0;
								  sclk_divider <= 5'd0;
								  ADC_SCK <= 1'b0;
								  adc_state <= TRANSFER;
							 end
							 else begin
								  conv_counter <= conv_counter + 1'b1;
							 end
						end
						// STATE 3: SERIAL DATA TRANSFER
						TRANSFER: begin
							 if (sclk_divider == 5'd24) begin
								  sclk_divider <= 5'd0;
								  // Rising edge of ADC clock
								  if (ADC_SCK == 1'b0) begin
										ADC_SCK <= 1'b1;
										adc_data_shift <= {adc_data_shift[10:0], ADC_SDO};
								  end
								  // Falling edge of ADC clock
								  else begin
										ADC_SCK <= 1'b0;
										if (bit_counter == 4'd11) begin
											 adc_state <= SAVE_DATA;
										end
										else begin
											 bit_counter <= bit_counter + 1'b1;
											 // Send remaining configuration bits
											 if (bit_counter < 4'd5) begin
												  adc_config_shift <= {adc_config_shift[4:0], 1'b0};
												  ADC_SDI <= adc_config_shift[4];
											 end
											 else begin
												  ADC_SDI <= 1'b0;
											 end
										end
								  end
							 end
							 else begin
								  sclk_divider <= sclk_divider + 1'b1;
							 end
						end
						// STATE 4: SAVE ADC READING
						SAVE_DATA: begin
							 if (have_previous) begin
								  if (previous_channel == 1'b0) begin
										joystick_x <= adc_data_shift;
								  end
								  else begin
										joystick_y <= adc_data_shift;
								  end
							 end
							 previous_channel <= next_channel;
							 next_channel <= ~next_channel;
							 have_previous <= 1'b1;
							 sample_counter <= 16'd0;
							 adc_state <= WAIT_SAMPLE;
						end
						default: begin
							 adc_state <= WAIT_SAMPLE;
						end
				  endcase
			 end
		end
		//Player Movement
		wire move_left;
		wire move_right;
		wire move_up;
		wire move_down;
		assign move_left  = (joystick_x < 12'd1350);
		assign move_right = (joystick_x > 12'd1950);
		assign move_up    = (joystick_y < 12'd1350);
		assign move_down  = (joystick_y > 12'd1950);
		// Movement Clock
		reg [19:0] move_counter;
		// Player movement
		always @(posedge CLOCK_50 or negedge reset_n) begin
			  if (!reset_n) begin
				   player_x <= 10'd0;
				   player_y <= 10'd0;
				   move_counter <= 20'd0;
					moving <= 1'b0;
					facing_right <= 1'b1;
			  end
			  else if (spawn_player) begin
				   player_x <= spawn_x;
				   player_y <= spawn_y;
				   move_counter <= 20'd0;
					moving <= 1'b0;
					facing_right <= 1'b1;
			  end
			  else if (movement_enable) begin
					moving <= move_left || move_right || move_up || move_down;
					if (move_left)
						 facing_right <= 1'b0;
					else if (move_right)
						 facing_right <= 1'b1;
				   if (move_counter == 20'd999999) begin
						 move_counter <= 20'd0;
						 if (move_left)
							  player_x <= player_x - 10'd2;
						 else if (move_right)
							  player_x <= player_x + 10'd2;
						 if (move_up)
							  player_y <= player_y - 10'd2;
						 else if (move_down)
							  player_y <= player_y + 10'd2;
				   end
				   else begin
						 move_counter <= move_counter + 1'b1;
				   end
			  end
			  else begin
				   move_counter <= 20'd0;
			  end
		 end
endmodule