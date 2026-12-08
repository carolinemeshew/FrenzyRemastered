module exit_collision(
    input wire maze_ready,
    input wire [575:0] collision_map,
    input wire [9:0] player_next_x,
    input wire [9:0] player_next_y,
    output reg exit_reached
);
    integer left_edge;
    integer right_edge;
    integer top_edge;
    integer bottom_edge;
    integer i;
    integer cell_index;
    integer aperture_start;
    integer aperture_end;
    reg [3:0] cell_value;
    reg [3:0] partner_value;
    always @(*) begin
		  i = 0;
        exit_reached = 1'b0;
        left_edge = player_next_x;
        right_edge = player_next_x + 11;
        top_edge = player_next_y;
        bottom_edge = player_next_y + 23;
        cell_index = 0;
        aperture_start = 0;
        aperture_end = 0;
        cell_value = 4'b0000;
        partner_value = 4'b0000;
        if (maze_ready) begin
            // ------------------------------------------------
            // TOP exits
            // EXIT at row 0, followed by EXIT_H_END
            // Player must reach the top boundary.
            // ------------------------------------------------
            for (i = 0; i < 11; i = i + 1) begin
                cell_index = i;
                cell_value = collision_map[cell_index * 4 +: 4];
                partner_value = collision_map[(cell_index+1) * 4 +: 4];
                aperture_start = 104 + i * 36;
                aperture_end = aperture_start + 71;

                if ((cell_value == 4'b0011) && (partner_value == 4'b1000) && (top_edge <= 24) && (right_edge >= aperture_start) && (left_edge <= aperture_end))
                    exit_reached = 1'b1;
            end
            // ------------------------------------------------
            // BOTTOM exits
            // EXIT at row 11, followed by EXIT_H_END
            // Player must reach the bottom boundary.
            // ------------------------------------------------
            for (i = 0; i < 11; i = i + 1) begin
                cell_index = 132 + i;
                cell_value = collision_map[cell_index * 4 +: 4];
                partner_value = collision_map[(cell_index+1) * 4 +: 4];

                aperture_start = 104 + i * 36;
                aperture_end = aperture_start + 71;

                if ((cell_value == 4'b0011) && (partner_value == 4'b1000) && (bottom_edge >= 455) && (right_edge >= aperture_start) && (left_edge <= aperture_end))
                    exit_reached = 1'b1;
            end
            // ------------------------------------------------
            // LEFT exits
            // EXIT at column 0, followed by EXIT_V_END
            // Player must reach the left boundary.
            // ------------------------------------------------
            for (i = 0; i < 11; i = i + 1) begin
                cell_index = i * 12;
                cell_value = collision_map[cell_index * 4 +: 4];
                partner_value = collision_map[(cell_index+12) * 4 +: 4];

                aperture_start = 24 + i * 36;
                aperture_end = aperture_start + 71;

                if ((cell_value == 4'b0011) && (partner_value == 4'b1001) && (left_edge <= 104) && (bottom_edge >= aperture_start) && (top_edge <= aperture_end))
                    exit_reached = 1'b1;
            end
            // ------------------------------------------------
            // RIGHT exits
            // EXIT at column 11, followed by EXIT_V_END
            // Player must reach the right boundary.
            // ------------------------------------------------
            for (i = 0; i < 11; i = i + 1) begin
                cell_index = i * 12 + 11;
                cell_value = collision_map[cell_index * 4 +: 4];
                partner_value = collision_map[(cell_index+12) * 4 +: 4];
                aperture_start = 24 + i * 36;
                aperture_end = aperture_start + 71;
                if ((cell_value == 4'b0011) && (partner_value == 4'b1001) && (right_edge >= 535) && (bottom_edge >= aperture_start) && (top_edge <= aperture_end))
                    exit_reached = 1'b1;
            end
        end
    end
endmodule