// ------------------------------------------------------------
//  Lasers only move once every 500,000 clocks, so one laser slot is
//  examined per clock (all 128 slots every 2.56 us) instead of building
//  128 copies of the collision logic.
//  4-stage pipeline with short logic between registers and no
//  dividers (x/36 is a constant multiply, see div36):
//
//   S1  sample the scanned slot (position, active, owner)
//   S2  box edges, cell coordinates, laser-vs-player / laser-vs-enemy tests
//   S3  map lookups + wall test, "is this still the same laser" check
//   S4  write laser_kill / player_hit / enemy_hit pulses
//
// ------------------------------------------------------------
module laser_collision(
	input wire clk,
	input wire reset_n,
	input wire maze_ready,
	input wire [575:0] collision_map,
	input wire [127:0] laser_active,
	input wire [127:0] laser_owner,
	input wire [1279:0] laser_x_pos,
	input wire [1279:0] laser_y_pos,
	input wire [9:0] player_x,
	input wire [9:0] player_y,
	input wire [17:0] enemy_active,
	input wire [179:0] enemy_x,
	input wire [179:0] enemy_y,
	input wire [143:0] enemy_width,
	input wire [143:0] enemy_height,
	output reg [127:0] laser_kill,
	output reg player_hit,
	output reg [17:0] enemy_hit
);
	// ------------------------------------------------------------
	// floor(v / 36) for 0 <= v <= 431 without a divider.
	// (v * 1821) >> 16 equals v / 36 for every v in 0..511.
	// ------------------------------------------------------------
	function [3:0] div36;
		input [8:0] v;
		reg [19:0] p;
		begin
			p = v * 11'd1821;
			div36 = p[19:16];
		end
	endfunction
	// ------------------------------------------------------------
	// Stage 0: scan counter
	// ------------------------------------------------------------
	reg [6:0] scan_index;
	// ------------------------------------------------------------
	// Stage 1 registers: the sampled laser
	// ------------------------------------------------------------
	reg [6:0] s1_idx;
	reg s1_act;
	reg s1_own;
	reg [9:0] s1_x;
	reg [9:0] s1_y;
	// ------------------------------------------------------------
	// Stage 2: combinational work from the stage 1 registers
	// ------------------------------------------------------------
	// Laser hitbox is 4x4: x..x+3, y..y+3
	wire [10:0] s1_l = {1'b0, s1_x};
	wire [10:0] s1_t = {1'b0, s1_y};
	wire [10:0] s1_r = s1_l + 11'd3;
	wire [10:0] s1_b = s1_t + 11'd3;
	// Outside the maze counts as a wall hit
	wire s2_oob_c = (s1_l < 11'd104) || (s1_r >= 11'd536) || (s1_t < 11'd24) || (s1_b >= 11'd456);
	// Offsets into the maze (only meaningful when not out of bounds)
	wire [8:0] off_l = s1_l - 11'd104;
	wire [8:0] off_r = s1_r - 11'd104;
	wire [8:0] off_t = s1_t - 11'd24;
	wire [8:0] off_b = s1_b - 11'd24;
	wire [3:0] s2_fc_c = div36(off_l);
	wire [3:0] s2_lc_c = div36(off_r);
	wire [3:0] s2_fr_c = div36(off_t);
	wire [3:0] s2_lr_c = div36(off_b);
	// Enemy-owned laser vs player (player hitbox 12x24)
	wire [10:0] pl = {1'b0, player_x};
	wire [10:0] pt = {1'b0, player_y};
	wire s2_php_c = (s1_l <= pl + 11'd11) && (s1_r >= pl) && (s1_t <= pt + 11'd23) && (s1_b >= pt);
	// Player-owned laser vs every enemy hitbox
	reg [17:0] s2_ehit_c;
	reg [10:0] ex;
	reg [10:0] ey;
	reg [10:0] er;
	reg [10:0] eb;
	reg [7:0]  ew;
	reg [7:0]  eh;
	integer k;
	always @(*) begin
		s2_ehit_c = 18'b0;
		ex = 11'd0;
		ey = 11'd0;
		er = 11'd0;
		eb = 11'd0;
		ew = 8'd0;
		eh = 8'd0;
		for (k = 0; k < 18; k = k + 1) begin
			ew = enemy_width[k * 8 +: 8];
			eh = enemy_height[k * 8 +: 8];
			ex = {1'b0, enemy_x[k * 10 +: 10]};
			ey = {1'b0, enemy_y[k * 10 +: 10]};
			er = ex + {3'b000, ew} - 11'd1;
			eb = ey + {3'b000, eh} - 11'd1;
			if (enemy_active[k] && (ew != 8'd0) && (eh != 8'd0) && (s1_l <= er) && (s1_r >= ex) && (s1_t <= eb) && (s1_b >= ey))
				s2_ehit_c[k] = 1'b1;
		end
	end
	// Stage 2 registers
	reg [6:0]  s2_idx;
	reg s2_act;
	reg s2_own;
	reg s2_oob;
	reg [10:0] s2_l;
	reg [10:0] s2_t;
	reg [10:0] s2_r;
	reg [10:0] s2_b;
	reg [3:0] s2_fc;
	reg [3:0] s2_lc;
	reg [3:0] s2_fr;
	reg [3:0] s2_lr;
	reg s2_php;
	reg [17:0] s2_ehit;
	// ------------------------------------------------------------
	// Stage 3: map lookup and wall test (combinational from stage 2)
	// ------------------------------------------------------------
	reg s3_wall_c;
	reg [3:0] cell_value;
	integer ro, co, row, col, idx, cx, cy, wx, wy;
	always @(*) begin
		s3_wall_c = 1'b0;
		cell_value = 4'b0000;
		row = 0;
		col = 0;
		idx = 0;
		cx = 0;
		cy = 0;
		wx = 0;
		wy = 0;
		for (ro = 0; ro < 2; ro = ro + 1) begin
			for (co = 0; co < 2; co = co + 1) begin
				row = s2_fr + ro;
				col = s2_fc + co;
				if ((row <= s2_lr) && (col <= s2_lc) && (row < 12) && (col < 12)) begin
					idx = row * 12 + col;
					cell_value = collision_map[idx * 4 +: 4];
					cx = 104 + col * 36;
					cy = 24 + row * 36;
					// Horizontal wall types
					if ((cell_value == 4'b0001) || (cell_value == 4'b0110) || (cell_value == 4'b1010) || (cell_value == 4'b0101)) begin
						wy = (row == 11) ? cy + 31 : cy;
						if ((s2_r >= cx) && (s2_l <= cx + 35) && (s2_b >= wy) && (s2_t <= wy + 4))
							s3_wall_c = 1'b1;
					end
					// Vertical wall types
					if ((cell_value == 4'b0010) || (cell_value == 4'b0111) || (cell_value == 4'b1011) || (cell_value == 4'b0101)) begin
						wx = (col == 11) ? cx + 31 : cx;
						if ((s2_b >= cy) && (s2_t <= cy + 35) && (s2_r >= wx) && (s2_l <= wx + 4))
							s3_wall_c = 1'b1;
					end
				end
			end
		end
	end
	// Stage 3 registers
	reg [6:0] s3_idx;
	reg s3_act;
	reg s3_own;
	reg s3_wall;
	reg s3_php;
	reg [17:0] s3_ehit;
	reg s3_alive;
	// ------------------------------------------------------------
	// Pipeline registers
	// ------------------------------------------------------------
	always @(posedge clk or negedge reset_n) begin
		if (!reset_n) begin
			scan_index <= 7'd0;
			s1_idx <= 7'd0;
			s1_act <= 1'b0;
			s1_own <= 1'b0;
			s1_x <= 10'd0;
			s1_y <= 10'd0;
			s2_idx <= 7'd0;
			s2_act <= 1'b0;
			s2_own <= 1'b0;
			s2_oob <= 1'b0;
			s2_l <= 11'd0;
			s2_t <= 11'd0;
			s2_r <= 11'd0;
			s2_b <= 11'd0;
			s2_fc <= 4'd0;
			s2_lc <= 4'd0;
			s2_fr <= 4'd0;
			s2_lr <= 4'd0;
			s2_php <= 1'b0;
			s2_ehit <= 18'b0;
			s3_idx <= 7'd0;
			s3_act <= 1'b0;
			s3_own <= 1'b0;
			s3_wall <= 1'b0;
			s3_php <= 1'b0;
			s3_ehit <= 18'b0;
			s3_alive <= 1'b0;
			laser_kill <= 128'b0;
			player_hit <= 1'b0;
			enemy_hit <= 18'b0;
		end
		else begin
			scan_index <= scan_index + 7'd1;
			// ---- S1: sample the scanned slot
			s1_idx <= scan_index;
			s1_act <= maze_ready && laser_active[scan_index];
			s1_own <= laser_owner[scan_index];
			s1_x <= laser_x_pos[scan_index * 10 +: 10];
			s1_y <= laser_y_pos[scan_index * 10 +: 10];
			// ---- S2: geometry and entity tests
			s2_idx <= s1_idx;
			s2_act <= s1_act;
			s2_own <= s1_own;
			s2_oob <= s2_oob_c;
			s2_l <= s1_l;
			s2_t <= s1_t;
			s2_r <= s1_r;
			s2_b <= s1_b;
			s2_fc <= s2_fc_c;
			s2_lc <= s2_lc_c;
			s2_fr <= s2_fr_c;
			s2_lr <= s2_lr_c;
			s2_php <= s2_php_c;
			s2_ehit <= s2_ehit_c;
			// ---- S3: wall test
			s3_idx <= s2_idx;
			s3_act <= s2_act;
			s3_own <= s2_own;
			s3_wall <= s2_oob || s3_wall_c;
			s3_php <= s2_php;
			s3_ehit <= s2_ehit;
			// The kill pulse reaches the laser two clocks after this point. If
			// the laser that was sampled died meanwhile and the slot was reused,
			// a late kill would hit the NEW laser. A reused slot cannot be active
			// yet on this clock, so require the slot to still be active now.
			s3_alive <= laser_active[s2_idx];
			// ---- S4: results (one-clock pulses, as before)
			laser_kill <= 128'b0;
			laser_kill[s3_idx] <= s3_act && s3_alive && (s3_wall || (s3_own ? s3_php : (|s3_ehit)));
			// A laser that hits a wall disappears and cannot also damage an
			// entity behind that wall on the same check
			player_hit <= s3_act && s3_alive && !s3_wall && s3_own && s3_php;
			enemy_hit <= (s3_act && s3_alive && !s3_wall && !s3_own) ? s3_ehit : 18'b0;
		end
	end
endmodule