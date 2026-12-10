module tank_animation(
    input wire CLOCK_50,
    input wire reset_n,
    input wire moving,
    input wire facing_right,
    output reg [3:0] frame_select
);
    reg [25:0] animation_counter;
    reg animation_step;
    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            animation_counter <= 26'd0;
            animation_step <= 1'b0;
        end
        else if (!moving) begin
            animation_counter <= 26'd0;
            animation_step <= 1'b0;
        end
        else if (animation_counter == 26'd4999999) begin
            animation_counter <= 26'd0;
            animation_step <= !animation_step;
        end
        else begin
            animation_counter <= animation_counter + 1'b1;
        end
    end
    always @(*) begin
        if (!moving || !animation_step) begin
            frame_select = facing_right ? 4'd0 : 4'd1;
        end
        else begin
            frame_select = 4'd2;
        end
    end
endmodule
