module collision(
    input wire CLOCK_50,
    input wire reset_n,
    input wire maze_ready,
    input wire [575:0] collision_map,
    // Player current and proposed positions
    input wire [9:0] player_x,
    input wire [9:0] player_y,
    input wire [9:0] player_next_x,
    input wire [9:0] player_next_y,
    // Enemy pool
    input wire [17:0] enemy_active,
    input wire [179:0] enemy_x,
    input wire [179:0] enemy_y,
    input wire [179:0] enemy_next_x,
    input wire [179:0] enemy_next_y,
    input wire [143:0] enemy_width,
    input wire [143:0] enemy_height,
    // Laser pool
    input wire [127:0] laser_active,
    input wire [127:0] laser_owner,
    input wire [1279:0] laser_x_pos,
    input wire [1279:0] laser_y_pos,
	 // Player movement
    output wire player_x_movement_allowed,
    output wire player_y_movement_allowed,
	 // Robot movement
    output wire [17:0] robot_movement_allowed,
	 // Skeleton and Tank movement
	 output wire [17:0] enemy_move_left_allowed,
    output wire [17:0] enemy_move_right_allowed,
    output wire [17:0] enemy_move_up_allowed,
    output wire [17:0] enemy_move_down_allowed,
	 // Gameplay
    output wire exit_reached,
    output reg player_died,
    output wire [17:0] enemy_defeated,
    output wire [127:0] laser_kill
);

    wire [17:0] enemy_contact;
    wire player_enemy_contact;
    wire laser_player_hit;
    wire [17:0] laser_enemy_hit;
    wire death_condition;
    reg death_condition_previous;
    // ------------------------------------------------------------
    // Wall collision
    // ------------------------------------------------------------
    wall_collision WALLS(
        .clk(CLOCK_50),
        .reset_n(reset_n),
        .maze_ready(maze_ready),
        .collision_map(collision_map),
        .player_x(player_x),
        .player_y(player_y),
        .player_next_x(player_next_x),
        .player_next_y(player_next_y),
        .player_x_movement_allowed(player_x_movement_allowed),
        .player_y_movement_allowed(player_y_movement_allowed),
        .enemy_active(enemy_active),
		  .enemy_x(enemy_x),
        .enemy_y(enemy_y),
        .enemy_next_x(enemy_next_x),
        .enemy_next_y(enemy_next_y),
        .enemy_width(enemy_width),
        .enemy_height(enemy_height),
        .robot_movement_allowed(robot_movement_allowed),
        .enemy_move_left_allowed(enemy_move_left_allowed),
        .enemy_move_right_allowed(enemy_move_right_allowed),
        .enemy_move_up_allowed(enemy_move_up_allowed),
        .enemy_move_down_allowed(enemy_move_down_allowed)
    );
    // ------------------------------------------------------------
    // Exit collision
    // ------------------------------------------------------------
    exit_collision EXITS(
        .maze_ready(maze_ready),
        .collision_map(collision_map),
        .player_next_x(player_next_x),
        .player_next_y(player_next_y),
        .exit_reached(exit_reached)
    );
    // ------------------------------------------------------------
    // Player and enemy contact
    // ------------------------------------------------------------
    entity_collision CONTACT(
        .player_next_x(player_next_x),
        .player_next_y(player_next_y),
        .enemy_active(enemy_active),
        .enemy_next_x(enemy_next_x),
        .enemy_next_y(enemy_next_y),
        .enemy_width(enemy_width),
        .enemy_height(enemy_height),
        .enemy_contact(enemy_contact),
        .player_enemy_contact(player_enemy_contact)
    );
    // ------------------------------------------------------------
    // Player and enemy laser collision
    // ------------------------------------------------------------
    laser_collision LASERS(
        .clk(CLOCK_50),
        .reset_n(reset_n),
        .maze_ready(maze_ready),
        .collision_map(collision_map),
        .laser_active(laser_active),
        .laser_owner(laser_owner),
        .laser_x_pos(laser_x_pos),
        .laser_y_pos(laser_y_pos),
        .player_x(player_x),
        .player_y(player_y),
        .enemy_active(enemy_active),
        .enemy_x(enemy_x),
        .enemy_y(enemy_y),
        .enemy_width(enemy_width),
        .enemy_height(enemy_height),
        .laser_kill(laser_kill),
        .player_hit(laser_player_hit),
        .enemy_hit(laser_enemy_hit)
    );
    // ------------------------------------------------------------
    // Scoring and death conditions
    // ------------------------------------------------------------
    assign enemy_defeated = laser_enemy_hit;
    assign death_condition = player_enemy_contact | laser_player_hit;
    // Generate one player-death pulse per contact
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            death_condition_previous <= 1'b0;
            player_died <= 1'b0;
        end
        else begin
            player_died <= death_condition && !death_condition_previous;
            death_condition_previous <= death_condition;
        end
    end
endmodule