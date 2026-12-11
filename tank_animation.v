
module tank_animation(
    input wire CLOCK_50,
    input wire reset_n,
    input wire moving,
    input wire facing_right,
    output reg [3:0] frame_select
);
    reg [22:0] animation_counter;
    reg [1:0] animation_step;
    //Movement clock to count animation cycles
	 // Each animation step lasts 0.1 seconds.
    // 50 MHz clock: 5,000,000 cycles.
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            animation_counter <= 23'd0;
            animation_step <= 2'd0;
        end
        else if (!moving) begin
            animation_counter <= 23'd0;
            animation_step <= 2'd0;
        end
        else if (animation_counter == 23'd4999999) begin
            animation_counter <= 23'd0;
            animation_step <= animation_step + 1'b1;
        end
        else begin
            animation_counter <= animation_counter + 1'b1;
        end
    end
    always @(*) begin
        if (!moving) begin
            frame_select = facing_right ? 4'd0 : 4'd1;
        end
        else begin
            case (animation_step)
                2'd0: frame_select = facing_right ? 4'd0 : 4'd1;
                2'd1: frame_select = 4'd2;
                2'd2: frame_select = facing_right ? 4'd1 : 4'd0;
                2'd3: frame_select = 4'd2;
                default: frame_select = facing_right ? 4'd0 : 4'd1;
            endcase
        end
    end
endmodule