// ------------------------------------------------------------
// enemy_shooter
//
// Generic "aim and fire" brain for any enemy type Each enemy 
// module instantiates one of these and sets the parameters for 
// its own size and difficulty.
//
// Behaviour:
//   After spawning, waits FIRST_SHOT_DELAY before it may shoot.
//   When the cooldown has expired and the target is lined up
//     horizontally, vertically or (optionally) diagonally, it
//     fires one laser and holds `shooting` high for SHOOT_HOLD
//     clocks (the enemy should stand still and show its shooting
//     frame while this is high).
//   Then waits COOLDOWN clocks before it may shoot again.
//
// It does NOT check walls between the enemy and the target: the
// laser simply dies when it hits a wall, like the arcade game.
//
// Laser direction codes match laser.v:
//   0 right, 1 left, 2 up, 3 down, 4 up-right, 5 up-left,
//   6 down-right, 7 down-left
// ------------------------------------------------------------
module enemy_shooter(
    input wire clk,
    input wire reset_n,
    input wire enable,
    input wire spawn, 
    input wire target_valid,
    input wire laser_ready, 
    input wire [9:0] enemy_x,
    input wire [9:0] enemy_y,
    input wire [9:0] target_x,
    input wire [9:0] target_y,
    // Shooting configuration supplied by the enemy module
	 input wire [7:0] enemy_width,
    input wire [7:0] enemy_height,
	 input wire [9:0] detection_range,
	 input wire allow_diagonal,
	 input wire fire_allowed,
    input wire [26:0] first_shot_delay,
    input wire [26:0] cooldown,
    output reg fire,        
    output reg [9:0] shot_x,  // laser start position (top-left of 4x4 laser)
    output reg [9:0] shot_y,
    output reg [3:0] shot_dir,
    output wire shooting,     // high while the enemy is in its shooting pose
    output reg aim_right      // which way to face while shooting
);
    // ------------------------------------------------------------
    // Fixed enemy and target dimensions
    // ------------------------------------------------------------
    localparam [7:0] TARGET_W = 8'd12;
    localparam [7:0] TARGET_H = 8'd24;
    localparam [9:0] ALIGN_TOLERANCE = 10'd4;
    localparam [26:0] SHOOT_HOLD = 27'd12500000; // 0.25 s
    // ------------------------------------------------------------
    // Centers of the enemy and the target
    // ------------------------------------------------------------
    wire [9:0] enemy_cx;
    wire [9:0] enemy_cy;
    wire [9:0] target_cx;
    wire [9:0] target_cy;
    assign enemy_cx  = enemy_x  + {3'b000, enemy_width[7:1]};
    assign enemy_cy  = enemy_y  + {3'b000, enemy_height[7:1]};
    assign target_cx = target_x + {3'b000, TARGET_W[7:1]};
    assign target_cy = target_y + {3'b000, TARGET_H[7:1]};
    // ------------------------------------------------------------
    // Signed distance (11 bits) and absolute distance (10 bits)
    // dx_neg = target is to the left, dy_neg = target is above
    // ------------------------------------------------------------
    wire [10:0] dx;
    wire [10:0] dy;
    assign dx = {1'b0, target_cx} - {1'b0, enemy_cx};
    assign dy = {1'b0, target_cy} - {1'b0, enemy_cy};
    wire dx_neg;
    wire dy_neg;
    assign dx_neg = dx[10];
    assign dy_neg = dy[10];
    wire [10:0] dx_abs_full;
    wire [10:0] dy_abs_full;
    assign dx_abs_full = dx_neg ? (11'd0 - dx) : dx;
    assign dy_abs_full = dy_neg ? (11'd0 - dy) : dy;
    wire [9:0] adx;
    wire [9:0] ady;
    assign adx = dx_abs_full[9:0];
    assign ady = dy_abs_full[9:0];
    wire [9:0] diag_error;
    assign diag_error = (adx > ady) ? (adx - ady) : (ady - adx);
    // ------------------------------------------------------------
    // Line-up tests and detection range tests
    // ------------------------------------------------------------
    wire aligned_h;
    wire aligned_v;
    wire aligned_d;
    wire in_range;
	 wire [19:0] adx_squared;
    wire [19:0] ady_squared;
    wire [19:0] range_squared;
    wire [20:0] distance_squared;
	 assign adx_squared = adx * adx;
    assign ady_squared = ady * ady;
    assign range_squared = detection_range * detection_range;
    assign distance_squared = {1'b0, adx_squared} + {1'b0, ady_squared};
    assign aligned_h = (ady <= ALIGN_TOLERANCE);
    assign aligned_v = (adx <= ALIGN_TOLERANCE);
    assign aligned_d = (allow_diagonal != 0) && (diag_error <= ALIGN_TOLERANCE);
    // A detection range of zero means unlimited range.
    assign in_range = (detection_range == 10'd0) || (distance_squared <= {1'b0, range_squared});
    reg aim_valid;
    reg [3:0] aim_dir;
    always @(*) begin
        aim_valid = 1'b1;
        aim_dir = 4'd0;
        if (aligned_h)
            aim_dir = dx_neg ? 4'd1 : 4'd0;           // left / right
        else if (aligned_v)
            aim_dir = dy_neg ? 4'd2 : 4'd3;           // up / down
        else if (aligned_d) begin
            if (dy_neg)
                aim_dir = dx_neg ? 4'd5 : 4'd4;       // up-left / up-right
            else
                aim_dir = dx_neg ? 4'd7 : 4'd6;       // down-left / down-right
        end
        else
            aim_valid = 1'b0;
    end
    // ------------------------------------------------------------
    // Cooldown / shooting state machine (one shared timer)
    // ------------------------------------------------------------
    localparam WAITING  = 1'b0;
    localparam SHOOTING = 1'b1;
    reg state;
    reg [26:0] timer;
    assign shooting = (state == SHOOTING);
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= WAITING;
            timer <= first_shot_delay;
            fire <= 1'b0;
            shot_x <= 10'd0;
            shot_y <= 10'd0;
            shot_dir <= 4'd0;
            aim_right <= 1'b1;
        end
        else begin
            // fire is a one-clock pulse
            fire <= 1'b0;
            if (spawn || !enable) begin
                state <= WAITING;
                timer <= first_shot_delay;
            end
            else begin
                case (state)
                    WAITING: begin
                        if (timer != 27'd0)
                            timer <= timer - 27'd1;
                        else if (target_valid && laser_ready && aim_valid && in_range && fire_allowed) begin
                            fire <= 1'b1;
                            // Laser is 4x4, so start it centered on the enemy
                            shot_x <= enemy_cx - 10'd2;
                            shot_y <= enemy_cy - 10'd2;
                            shot_dir <= aim_dir;
                            aim_right <= !dx_neg;
                            state <= SHOOTING;
                            timer <= SHOOT_HOLD;
                        end
                    end
                    SHOOTING: begin
                        if (timer != 27'd0)
                            timer <= timer - 27'd1;
                        else begin
                            state <= WAITING;
                            timer <= cooldown;
                        end
                    end
						  default: begin
                        state <= WAITING;
                        timer <= first_shot_delay;
                    end
                endcase
            end
        end
    end
endmodule