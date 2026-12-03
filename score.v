module score(
	input clk,
	input rst,
	input enemy_defeated,
	input level_up,
	input [9:0] pixel_x, 
	input [9:0] pixel_y,
	input [1:0] lives, 
	input display_active, 
	output pixel_active,
	output wire [7:0] VGA_R, 
	output wire [7:0] VGA_G, 
	output wire [7:0] VGA_B
);
// Additional Features: Points for additional enemy types

    // ------------------------------------------------
    // SCORE AND LEVEL
    // ------------------------------------------------
    reg [19:0] score_value;
    reg [9:0] level_value;
	 reg [34:0] font_bits;
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            score_value <= 0;
            level_value <= 1;
        end
        else begin
            if (enemy_defeated && score_value <= 999949)
                score_value <= score_value + 50;
            if (level_up && level_value < 999)
                level_value <= level_value + 1;
        end
    end
    function [34:0] font;
        input [7:0] c;
        begin
            case (c)
                "0": font=35'b01110_10001_10011_10101_11001_10001_01110;
                "1": font=35'b00100_01100_00100_00100_00100_00100_01110;
                "2": font=35'b01110_10001_00001_00010_00100_01000_11111;
                "3": font=35'b11110_00001_00001_01110_00001_00001_11110;
                "4": font=35'b00010_00110_01010_10010_11111_00010_00010;
                "5": font=35'b11111_10000_10000_11110_00001_00001_11110;
                "6": font=35'b01110_10000_10000_11110_10001_10001_01110;
                "7": font=35'b11111_00001_00010_00100_01000_01000_01000;
                "8": font=35'b01110_10001_10001_01110_10001_10001_01110;
                "9": font=35'b01110_10001_10001_01111_00001_00001_01110;
                "A": font=35'b01110_10001_10001_11111_10001_10001_10001;
                "C": font=35'b01110_10001_10000_10000_10000_10001_01110;
                "E": font=35'b11111_10000_10000_11110_10000_10000_11111;
                "I": font=35'b11111_00100_00100_00100_00100_00100_11111;
                "L": font=35'b10000_10000_10000_10000_10000_10000_11111;
                "O": font=35'b01110_10001_10001_10001_10001_10001_01110;
                "R": font=35'b11110_10001_10001_11110_10100_10010_10001;
                "S": font=35'b01111_10000_10000_01110_00001_00001_11110;
                "V": font=35'b10001_10001_10001_10001_10001_01010_00100;
                ":": font=35'b00000_00100_00100_00000_00100_00100_00000;
                default: font=0;
            endcase
        end
    endfunction
    // ------------------------------------------------
    // SELECT CHARACTER
    // ------------------------------------------------
    reg [7:0] character;
    reg [3:0] digit;
    reg [3:0] char_index;
    reg [34:0] letter;
    reg text_pixel;
	 integer font_index;
    always @(*) begin
        character = " ";
        char_index = 0;
        digit = 0;
        letter = 0;
        text_pixel = 0;
        if (pixel_y >= 461 && pixel_y < 475) begin
            // LEVEL at x=112
            if (pixel_x >= 112 && pixel_x < 232) begin
                char_index = (pixel_x - 112) / 12;
                case (char_index)
                    0: character = "L";
                    1: character = "E";
                    2: character = "V";
                    3: character = "E";
                    4: character = "L";
                    5: character = ":";
                    6: character = " ";
                    7: character = "0" + ((level_value / 100) % 10);
                    8: character = "0" + ((level_value / 10) % 10);
                    9: character = "0" + (level_value % 10);
                    default: character = " ";
                endcase
					 font_bits = font(character);
                font_index = (((pixel_y - 461) / 2) * 5) + (((pixel_x - 112) % 12) / 2);
                text_pixel = font_bits[34 - font_index];
            end
            // LIVES label at x=242
            else if (pixel_x >= 242 && pixel_x < 314) begin
                char_index = (pixel_x - 242) / 12;
                case (char_index)
                    0: character = "L";
                    1: character = "I";
                    2: character = "V";
                    3: character = "E";
                    4: character = "S";
                    5: character = ":";
                    default: character = " ";
                endcase
                font_bits = font(character);
                font_index = (((pixel_y - 461) / 2) * 5) + (((pixel_x - 242) % 12) / 2);
                text_pixel = font_bits[34 - font_index];
            end
            // SCORE at x=370
            else if (pixel_x >= 370 && pixel_x < 526) begin
                char_index = (pixel_x - 370) / 12;
                case (char_index)
                    0: character = "S";
                    1: character = "C";
                    2: character = "O";
                    3: character = "R";
                    4: character = "E";
                    5: character = ":";
                    6: character = " ";
                    7: character = "0" + ((score_value / 100000) % 10);
                    8: character = "0" + ((score_value / 10000) % 10);
                    9: character = "0" + ((score_value / 1000) % 10);
                    10: character = "0" + ((score_value / 100) % 10);
                    11: character = "0" + ((score_value / 10) % 10);
                    12: character = "0" + (score_value % 10);
                    default: character = " ";
                endcase
                font_bits = font(character);
                font_index = (((pixel_y - 461) / 2) * 5) + (((pixel_x - 370) % 12) / 2);
					 text_pixel = font_bits[34 - font_index];
				end
        end
    end
    wire sprite_pixel;
    reg [8:0] sprite_addr;
    reg sprite_visible;
    always @(*) begin
        sprite_addr = 0;
        sprite_visible = 0;
        if (pixel_y >= 456 && pixel_y < 480) begin
            if (pixel_x >= 318 && pixel_x < 330 && lives >= 1) begin
                sprite_visible = 1;
                sprite_addr = ((pixel_y - 456) * 12) + (pixel_x - 318);
            end
            else if (pixel_x >= 332 && pixel_x < 344 && lives >= 2) begin
                sprite_visible = 1;
                sprite_addr = ((pixel_y - 456) * 12) + (pixel_x - 332);
            end
            else if (pixel_x >= 346 && pixel_x < 358 && lives >= 3) begin
                sprite_visible = 1;
                sprite_addr = ((pixel_y - 456) * 12) + (pixel_x - 346);
            end
        end
    end
    player_sprite_rom LIFE(.frame_select(4'd3), .pixel_addr(sprite_addr), .sprite_pixel(sprite_pixel));
    assign pixel_active = display_active && (text_pixel || (sprite_visible && sprite_pixel));
    assign VGA_R = pixel_active && text_pixel ? 8'hFF : 8'h00;
    assign VGA_G = pixel_active ? 8'hFF : 8'h00;
    assign VGA_B = pixel_active && text_pixel ? 8'hFF : 8'h00;
endmodule