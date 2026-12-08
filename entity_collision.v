module entity_collision(
	input wire [9:0] player_next_x,
   input wire [9:0] player_next_y,
   input wire [17:0] enemy_active,
   input wire [179:0] enemy_next_x,
   input wire [179:0] enemy_next_y,
   input wire [143:0] enemy_width,
   input wire [143:0] enemy_height,
   output reg [17:0] enemy_contact,
   output wire player_enemy_contact
);
	// Player-Enemy hitbox contact
	// enemy_contact[i] is high when the player's proposed hitbox overlaps enemy i
   integer i;

   integer p_left;
	integer p_right;
	integer p_top;
	integer p_bottom;
   integer e_left;
	integer e_right;
	integer e_top;
	integer e_bottom;

	always @(*) begin
       enemy_contact = 18'b0;
       p_left = player_next_x;
       p_right = player_next_x + 11;
       p_top = player_next_y;
       p_bottom = player_next_y + 23;
       e_left = 0;
       e_right = 0;
       e_top = 0;
       e_bottom = 0;
       for (i = 0; i < 18; i = i + 1) begin
           if (enemy_active[i] && (enemy_width[i * 8 +: 8] != 0) && (enemy_height[i * 8 +: 8] != 0)) begin
               e_left = enemy_next_x[i * 10 +: 10];
               e_top = enemy_next_y[i * 10 +: 10];
               e_right = e_left + enemy_width[i * 8 +: 8] - 1;
               e_bottom = e_top + enemy_height[i * 8 +: 8] - 1;
               if ((p_left <= e_right) && (p_right >= e_left) && (p_top <= e_bottom) && (p_bottom >= e_top))
                   enemy_contact[i] = 1'b1;
           end
       end
   end
	assign player_enemy_contact = |enemy_contact;
endmodule
