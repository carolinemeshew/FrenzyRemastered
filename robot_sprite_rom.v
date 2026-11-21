// Frame IDs:
// 0 stand-left, 1 run-left-start, 2 run-left-middle, 3 run-left-end,
// 4 shoot-left, 5 stand-right, 6 run-right-start, 7 run-right-middle,
// 8 run-right-end, 9 shoot-right.
// sprite_pixel=0 means transparent; sprite_pixel=1 means green.
module robot_sprite_rom(
    input wire [3:0] frame_select,
    input wire [8:0] pixel_addr,
    output reg sprite_pixel
);
    reg [287:0] sprite_data;
    always @(*) begin
        case (frame_select)
            4'd0: sprite_data = 288'h0000F00F00F00001FC6F36F36F36F30F00F00F00F00F00F00F00F01F01F00F0000000000; // STAND_LEFT
            4'd1: sprite_data = 288'h0000780780780000FC1FC17C17C2784780780781E0260FF81FF0630630601E0000000000; // RUN_LEFT_START
            4'd2: sprite_data = 288'h0000780780780001FE67967987987A078078186606606801801801801801803000000000; // RUN_LEFT_MIDDLE
            4'd3: sprite_data = 288'h0000780780780001FE1FE171171E7E07007007007019061061F61F601601E00000000000; // RUN_LEFT_END
            4'd4: sprite_data = 288'h00003C03C03C000FFC03C03C03C03C03C03C03C03C03C03C03C03C03C03C0FC000000000; // SHOOT_LEFT
            4'd5: sprite_data = 288'h0000F00F00F00003F8CF6CF6CF6CF60F00F00F00F00F00F00F00F00F80F80F0000000000; // STAND_RIGHT
            4'd6: sprite_data = 288'h0001E01E01E00003F03F83E83E81E41E21E01E00780641FFFF8C60C60060078000000000; // RUN_RIGHT_START
            4'd7: sprite_data = 288'h0001E01E01E00007F89E69E69E15E11E01E0618606606801801801801801C01000000000; // RUN_RIGHT_MIDDLE
            4'd8: sprite_data = 288'h0001E01E01E00007F87F88E88E87E70E00E00E00E0098086F86F86806806007000000000; // RUN_RIGHT_END
            4'd9: sprite_data = 288'h0003C03C03C00003FF3C03C03C03C03C03C03C03C03C03C03C03C03C03C03F0000000000; // SHOOT_RIGHT
            default: sprite_data = 288'd0;
        endcase
        if (pixel_addr < 9'd288)
            sprite_pixel = sprite_data[9'd287 - pixel_addr];
        else
            sprite_pixel = 1'b0;
    end
endmodule