module skeleton_sprite_rom(
    input wire [3:0] frame_select,
    input wire [8:0] pixel_addr,
    output reg sprite_pixel
);
    reg [299:0] sprite_data;
    always @(*) begin
        case (frame_select)
            // STANDING FRONT
            4'd0: sprite_data = 300'h0007C3F8BA3F8FE1B07C040FE445115F5110407C040101F010040101F04411044110C600000;
            // WALK LEFT START
            4'd1: sprite_data = 300'h0007C3F8DE3F8FC07078040FE4457D445111F0100407C04010040100E0280A0280A07800000;
            // WALK LEFT MIDDLE
            4'd2: sprite_data = 300'h0007C3F8DE3F8FC07078040FE4457D445111F0100407C04010040101F04411044110CC00000;
            // WALK LEFT END
            4'd3: sprite_data = 300'h0007C3F8DE3F8FC07078040FE4457D445111F0100407C04010040103F882208822098600000;
            // STANDING BACK
            4'd4: sprite_data = 300'h0007C3F8FE3F8FE1F07C040FE445115F5110407C040101F010040101F04411044110C600000;
            // WALK RIGHT START
            4'd5: sprite_data = 300'h000F87F1EC7F0FC38078081FC88AFA88A223E020080F808020080201C050140501407800000;
            // WALK RIGHT MIDDLE
            4'd6: sprite_data = 300'h000F87F1EC7F0FC38078081FC88AFA88A223E020080F808020080203E08822088220CC00000;
            // WALK RIGHT END
            4'd7: sprite_data = 300'h000F87F1EC7F0FC38078081FC88AFA88A223E020080F808020080207F104411044118600000;
            default: sprite_data = 300'd0;
        endcase
        if (pixel_addr < 9'd300)
            sprite_pixel = sprite_data[9'd299 - pixel_addr];
        else
            sprite_pixel = 1'b0;
    end
endmodule
