module joystick_uart(
    input CLOCK_50,
    input reset_n,
    input uart_rx,

    output reg [9:0] joystick_x,
    output reg [9:0] joystick_y,
    output reg joystick_valid
);

    wire [7:0] rx_data;
    wire rx_valid;

    reg [2:0] packet_state;

    reg [1:0] x_upper;
    reg [1:0] y_upper;

    localparam WAIT_START = 3'd0;
    localparam READ_X_HI  = 3'd1;
    localparam READ_X_LO  = 3'd2;
    localparam READ_Y_HI  = 3'd3;
    localparam READ_Y_LO  = 3'd4;

    uart_receiver UART(
        .CLOCK_50(CLOCK_50),
        .reset_n(reset_n),
        .uart_rx(uart_rx),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    always @(posedge CLOCK_50 or negedge reset_n) begin

        if (!reset_n) begin
            packet_state <= WAIT_START;

            x_upper <= 0;
            y_upper <= 0;

            joystick_x <= 10'd512;
            joystick_y <= 10'd512;

            joystick_valid <= 0;
        end

        else begin

            joystick_valid <= 0;

            if (rx_valid) begin

                case (packet_state)

                    WAIT_START: begin
                        if (rx_data == 8'hA5) begin
                            packet_state <= READ_X_HI;
                        end
                    end

                    READ_X_HI: begin
                        x_upper <= rx_data[1:0];
                        packet_state <= READ_X_LO;
                    end

                    READ_X_LO: begin
                        joystick_x <= {x_upper, rx_data};
                        packet_state <= READ_Y_HI;
                    end

                    READ_Y_HI: begin
                        y_upper <= rx_data[1:0];
                        packet_state <= READ_Y_LO;
                    end

                    READ_Y_LO: begin
                        joystick_y <= {y_upper, rx_data};

                        joystick_valid <= 1'b1;

                        packet_state <= WAIT_START;
                    end

                    default: begin
                        packet_state <= WAIT_START;
                    end

                endcase
            end
        end
    end

endmodule