module tank_sprite_rom(
    input wire [3:0] frame_select,
    input wire [8:0] pixel_addr,
    output reg sprite_pixel
);
    reg [431:0] sprite_data;
	 
    always @(*)
	 begin
        case (frame_select)
            4'd0: sprite_data = 432'h01FF8003FFC00781E00F81F00F99F00F99F00F81F00781E003FFC019FF9818FF180FFFF00FFFF01FC3F81FC0001FC000000000000000; // TANK_RIGHT_UP
            4'd1: sprite_data = 432'h01FF8003FFC00781E00F81F00F99F00F99F00F81F00781E003FFC019FF9818FF180FFFF00FFFF01FC3F80003F80003F8000000000000; // TANK_LEFT_UP
            4'd2: sprite_data = 432'h01FF8003FFC00781E00F81F00F99F00F99F00F81F00781E003FFC019FF9818FF180FFFF00FFFF01FC3F81FC3F81FC3F8000000000000; // TANK_FEET_DOWN
            default: sprite_data = 432'd0;
        endcase

        if (pixel_addr < 9'd432)
            sprite_pixel = sprite_data[9'd431 - pixel_addr];
        else
            sprite_pixel = 1'b0;
    end
endmodule