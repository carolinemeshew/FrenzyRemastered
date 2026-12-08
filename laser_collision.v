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
   function laser_hits_wall;
       input [9:0] lx;
       input [9:0] ly;
       input [575:0] map_bits;
       integer l, r, t, b, fr, lr, fc, lc;
       integer ro, co, row, col, idx, cx, cy, wx, wy;
       reg [3:0] cell_value;
       reg hit;
       begin
           // Default values for all temporary variables
			  hit = 1'b0;
			  l = 0;
			  r = 0;
			  t = 0;
			  b = 0;
			  fr = 0;
			  lr = 0;
			  fc = 0;
			  lc = 0;
			  ro = 0;
			  co = 0;
			  row = 0;
			  col = 0;
			  idx = 0;
			  cx = 0;
			  cy = 0;
			  wx = 0;
			  wy = 0;
			  cell_value = 4'b0000;
			  l = lx;
           t = ly;
           r = lx + 3;
           b = ly + 3;
           if ((l < 104) || (r >= 536) || (t < 24) || (b >= 456)) begin
               hit = 1'b1;
           end
           else begin
               fc = (l - 104) / 36;
               lc = (r - 104) / 36;
               fr = (t - 24) / 36;
               lr = (b - 24) / 36;
               for (ro = 0; ro < 2; ro = ro + 1) begin
                   for (co = 0; co < 2; co = co + 1) begin
                       row = fr + ro;
                       col = fc + co;
                       if ((row <= lr) && (col <= lc) && (row < 12) && (col < 12)) begin
                           idx = row * 12 + col;
                           cell_value = map_bits[idx * 4 +: 4];
                           cx = 104 + col * 36;
                           cy = 24 + row * 36;
                           if ((cell_value == 4'b0001) || (cell_value == 4'b0110) || (cell_value == 4'b1010) || (cell_value == 4'b0101)) begin
                               wy = (row == 11) ? cy + 31 : cy;
                               if ((r >= cx) && (l <= cx + 35) && (b >= wy) && (t <= wy + 4))
                                    hit = 1'b1;
                           end
                           if ((cell_value == 4'b0010) || (cell_value == 4'b0111) || (cell_value == 4'b1011) || (cell_value == 4'b0101)) begin
                               wx = (col == 11) ? cx + 31 : cx;
                               if ((b >= cy) && (t <= cy + 35) && (r >= wx) && (l <= wx + 4))
                                   hit = 1'b1;
                           end
                       end
                   end
               end
           end
           laser_hits_wall = hit;
       end
   endfunction
   // ------------------------------------------------------------
   // Time-multiplexed laser check
   // Lasers only move once every 500,000 clocks, so instead of
   // building 128 copies of the collision logic, one laser slot is
   // checked per clock. All 128 are re-checked every 128 clocks
   // (2.56 us). Outputs are registered one-clock pulses.
   // ------------------------------------------------------------
   reg [6:0] scan_index;
   reg kill_now;
   reg player_hit_now;
   reg [17:0] enemy_hit_now;
   integer i;
   integer lx;
   integer ly;
   integer lr;
   integer lb;
   integer px;
   integer py;
   integer ex;
   integer ey;
   integer er;
   integer eb;
   always @(*) begin
       i = 0;
       kill_now = 1'b0;
       player_hit_now = 1'b0;
       enemy_hit_now = 18'b0;
       lx = laser_x_pos[scan_index * 10 +: 10];
       ly = laser_y_pos[scan_index * 10 +: 10];
       lr = lx + 3;
       lb = ly + 3;
       px = player_x; py = player_y;
       ex = 0; ey = 0; er = 0; eb = 0;
       if (maze_ready && laser_active[scan_index]) begin
           // A laser that hits a wall disappears and cannot also
           // damage an entity behind that wall on the same check
           if (laser_hits_wall(lx[9:0], ly[9:0], collision_map)) begin
               kill_now = 1'b1;
           end
           else begin
               // Enemy-owned laser can hit the player, never an enemy.
               if (laser_owner[scan_index]) begin
                   if ((lx <= px + 11) && (lr >= px) && (ly <= py + 23) && (lb >= py)) begin
                       player_hit_now = 1'b1;
                       kill_now = 1'b1;
                   end
               end
               // Player-owned laser can hit enemies, never the player
               else begin
                   for (i = 0; i < 8; i = i + 1) begin // Temporarily reduced from 18
                       if (enemy_active[i]) begin
                           ex = enemy_x[i * 10 +: 10];
                           ey = enemy_y[i * 10 +: 10];
                           er = ex + enemy_width[i * 8 +: 8] - 1;
                           eb = ey + enemy_height[i * 8 +: 8] - 1;
                           if ((enemy_width[i * 8 +: 8] != 0) && (enemy_height[i * 8 +: 8] != 0) && (lx <= er) && (lr >= ex) && (ly <= eb) && (lb >= ey)) begin
                               enemy_hit_now[i] = 1'b1;
                               kill_now = 1'b1;
                           end
                       end
                   end
               end
           end
       end
   end
   always @(posedge clk or negedge reset_n) begin
       if (!reset_n) begin
           scan_index <= 7'd0;
           laser_kill <= 128'b0;
           player_hit <= 1'b0;
           enemy_hit <= 18'b0;
       end
       else begin
           scan_index <= scan_index + 7'd1;
           laser_kill <= 128'b0;
           laser_kill[scan_index] <= kill_now;
           player_hit <= player_hit_now;
           enemy_hit <= enemy_hit_now;
       end
   end
endmodule
