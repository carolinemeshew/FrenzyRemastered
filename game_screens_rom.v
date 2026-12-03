// Screen IDs:
// 0 start-screen (Frenzy_Start_Screen),
// 1 start-game-screen (Frenzy_Start_Game_Screen),
// 2 game-over-screen (Frenzy_Game-Over_Screen).
// Covers the 432x432 maze region (MAZE_START_X=104, MAZE_START_Y=24) at native
// 432x432 resolution (1:1 VGA pixel mapping, total = 186,624 pixels).
// screen_pixel is 3-bit RGB {R, G, B}:
// 3'b000=black, 3'b001=blue, 3'b100=red, 3'b110=yellow, 3'b111=white.
module game_screens_rom(
    input  wire        clk,
    input  wire [1:0]  screen_select,
    input  wire [17:0] pixel_addr,
    output reg  [2:0]  screen_pixel
);
    (* ram_init_file = "Frenzy_Start_Screen.mif" *)
    reg [2:0] start_screen_rom [0:186623];
    (* ram_init_file = "Frenzy_Start_Game_Screen.mif" *)
    reg [2:0] start_game_rom [0:186623];
    (* ram_init_file = "Frenzy_Game-Over_Screen.mif" *)
    reg [2:0] game_over_rom [0:186623];
    reg [2:0] px_start, px_start_game, px_game_over;
    always @(posedge clk) begin
        if (pixel_addr < 18'd186624) begin
            px_start      <= start_screen_rom[pixel_addr];
            px_start_game <= start_game_rom[pixel_addr];
            px_game_over  <= game_over_rom[pixel_addr];
        end else begin
            px_start      <= 3'b000;
            px_start_game <= 3'b000;
            px_game_over  <= 3'b000;
        end
    end
    always @(*) begin
        case (screen_select)
            2'd0:    screen_pixel = px_start;
            2'd1:    screen_pixel = px_start_game;
            2'd2:    screen_pixel = px_game_over;
            default: screen_pixel = 3'b000;
        endcase
    end
endmodule