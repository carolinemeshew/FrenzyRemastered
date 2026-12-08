module laser_manager(
	input wire CLOCK_50,
	input wire reset_n,
	// Kills every laser (used when a new room is generated)
	input wire clear_all,
	// Shooter Information (shooter 0 = player, 1-18 = enemies)
	input wire [18:0] shooter_fire,
	input wire [189:0] shooter_start_x,
	input wire [189:0] shooter_start_y,
	input wire [75:0] shooter_direction,
	input wire [127:0] laser_kill,
	// Laser Information
	output wire [127:0] laser_active,
	output wire [127:0] laser_owner,
	output wire [1279:0] laser_x_pos,
	output wire [1279:0] laser_y_pos
);
	// ------------------------------------------------------------
	// Laser configuration
	// ------------------------------------------------------------
	localparam PLAYER_LASERS = 8;
	localparam ENEMY_SHOOTERS = 18;
	// Number of laser slots that really exist. The output buses stay
	// 128 wide so nothing else has to change; unused slots read as 0.
	localparam USED_LASERS = PLAYER_LASERS + ENEMY_SHOOTERS;
	localparam TOTAL_LASERS = 128;
	// ------------------------------------------------------------
	// Internal laser registers
	// ------------------------------------------------------------
	reg [127:0] laser_spawn;
	reg [9:0] laser_start_x [0:USED_LASERS-1];
	reg [9:0] laser_start_y [0:USED_LASERS-1];
	reg [3:0] laser_direction [0:USED_LASERS-1];
	reg [127:0] laser_owner_reg;
	integer slot;
	integer e;
	assign laser_owner = laser_owner_reg;
	// ------------------------------------------------------------
	// Laser allocation and spawning
	// ------------------------------------------------------------
	always @(posedge CLOCK_50 or negedge reset_n) begin
		if (!reset_n) begin
			laser_spawn <= 128'b0;
			laser_owner_reg <= 128'b0;
			for (slot = 0; slot < USED_LASERS; slot = slot + 1) begin
				laser_start_x[slot] <= 10'd0;
				laser_start_y[slot] <= 10'd0;
				laser_direction[slot] <= 4'd0;
			end
		end
		else begin
			laser_spawn <= 128'b0;
			// --------------------------------------------------
			// Player: first free slot among its own few slots
			// --------------------------------------------------
			begin : PLAYER_ALLOCATION
				reg found_slot;
				found_slot = 1'b0;
				if (shooter_fire[0] && !clear_all) begin
					for (slot = 0; slot < PLAYER_LASERS; slot = slot + 1) begin
						if (!found_slot && !laser_active[slot] && !laser_spawn[slot]) begin
							 found_slot = 1'b1;
							 laser_spawn[slot] <= 1'b1;
							 laser_start_x[slot] <= shooter_start_x[9:0];
							 laser_start_y[slot] <= shooter_start_y[9:0];
							 laser_direction[slot] <= shooter_direction[3:0];
							 laser_owner_reg[slot] <= 1'b0;
						end
					end
				end
			end
			// --------------------------------------------------
			// Enemies: fixed slot each, no searching needed
			// --------------------------------------------------
			for (e = 0; e < ENEMY_SHOOTERS; e = e + 1) begin
				if (shooter_fire[e + 1] && !clear_all && !laser_active[PLAYER_LASERS + e] && !laser_spawn[PLAYER_LASERS + e]) begin
					laser_spawn[PLAYER_LASERS + e] <= 1'b1;
					laser_start_x[PLAYER_LASERS + e] <= shooter_start_x[(e + 1) * 10 +: 10];
					laser_start_y[PLAYER_LASERS + e] <= shooter_start_y[(e + 1) * 10 +: 10];
					laser_direction[PLAYER_LASERS + e] <= shooter_direction[(e + 1) * 4 +: 4];
					laser_owner_reg[PLAYER_LASERS + e] <= 1'b1;
				end
			end
		end
	end
	// Verilog Generate Loop
	// Builds a laser only for the slots that are used; the rest of the
	// 128-wide buses are tied to 0.
	genvar j;
	generate
		for (j = 0; j < TOTAL_LASERS; j = j + 1) begin : LASER_ARRAY
			if (j < USED_LASERS) begin : USED_SLOT
				laser LASER(
					.CLOCK_50(CLOCK_50),
					.reset_n(reset_n),
					.spawn(laser_spawn[j]),
					.kill(laser_kill[j] | clear_all),
					.start_x(laser_start_x[j]),
					.start_y(laser_start_y[j]),
					.direction(laser_direction[j]),
					//[j*10 +: 10] selects this laser's 10 bits of the big bus
					.laser_x(laser_x_pos[j*10 +: 10]),
					.laser_y(laser_y_pos[j*10 +: 10]),
					.active(laser_active[j])
				);
			end
			else begin : UNUSED_SLOT
				assign laser_x_pos[j*10 +: 10] = 10'd0;
				assign laser_y_pos[j*10 +: 10] = 10'd0;
				assign laser_active[j] = 1'b0;
			end
		end
	endgenerate
endmodule
