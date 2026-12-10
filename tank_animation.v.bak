module tank_animation(
    input wire CLOCK_50,
    input wire reset_n,
    input wire moving,
    output reg [3:0] frame_select
);
    reg [25:0] animation_counter;
    reg [1:0] animation_step;

    always @(posedge CLOCK_50 or negedge reset_n)
	 begin
        if (!reset_n)
		  begin
            animation_counter <= 26'd0;
            animation_step <= 2'd0;
        end
        else if (!moving)
		  begin
            animation_counter <= 26'd0;
            animation_step <= 2'd0;
        end
        else if (animation_counter == 26'd4999999)
		  begin
            animation_counter <= 26'd0;
            animation_step <= animation_step + 2'd1;
        end
        else
		  begin
            animation_counter <= animation_counter + 1'b1;
        end
    end

	 //Animation Cycling
    always @(*)
	 begin
        if (!moving)
		  begin
            frame_select = 4'd0;
        end
        else
		  begin
            case (animation_step)
                2'd0: frame_select = 4'd0;
                2'd1: frame_select = 4'd1;
                2'd2: frame_select = 4'd2;
                2'd3: frame_select = 4'd0;
            endcase
        end
    end
endmodule