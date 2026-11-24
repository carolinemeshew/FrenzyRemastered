module uart_receiver(
    input CLOCK_50,
    input reset_n,
    input uart_rx,

    output reg [7:0] rx_data,
    output reg rx_valid
);

	 //Parameters for Arduino
    parameter CLOCK_FREQ = 50000000;
    parameter BAUD_RATE = 9600;

	 //Verilog Parameters
    localparam CLKS_PER_BIT = CLOCK_FREQ / BAUD_RATE;
    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state;

    reg [15:0] clock_count;
    reg [2:0] bit_index;

    reg [7:0] data_buffer;

    // Synchronize asynchronous UART input
    reg rx_sync_1;
    reg rx_sync_2;
	 
    always @(posedge CLOCK_50 or negedge reset_n) begin
		  //Reset Section
        if (!reset_n) begin
            rx_sync_1 <= 1'b1;
            rx_sync_2 <= 1'b1;
        end
		  //Syncs data from arduino
        else begin
            rx_sync_1 <= uart_rx;
            rx_sync_2 <= rx_sync_1;
        end
    end

    always @(posedge CLOCK_50 or negedge reset_n) begin

		  //Reset section
        if (!reset_n) begin
            state <= IDLE;
            clock_count <= 0;
            bit_index <= 0;
            data_buffer <= 0;
            rx_data <= 0;
            rx_valid <= 0;
        end

        else begin

            // Default: valid is a one-clock-cycle pulse
            rx_valid <= 1'b0;

            case (state)
					 //Idle State starting waits for new uart signal from arduino
                IDLE: begin
                    clock_count <= 0;
                    bit_index <= 0;

                    if (rx_sync_2 == 1'b0) begin
                        state <= START;
                    end
                end
					 //Detects new signal and begins recording it until LOW is detected again
                START: begin
                    if (clock_count == (CLKS_PER_BIT / 2) - 1) begin
                        clock_count <= 0;

                        if (rx_sync_2 == 1'b0) begin
                            state <= DATA;
                        end
                        else begin
                            state <= IDLE;
                        end
                    end
                    else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end
					 //Starts collection of bits
                DATA: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin

                        clock_count <= 0;

                        data_buffer[bit_index] <= rx_sync_2;

                        if (bit_index == 3'd7) begin
                            bit_index <= 0;
                            state <= STOP;
                        end
                        else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end
                    else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end
					 //Detects 
                STOP: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin

                        clock_count <= 0;
                        state <= IDLE;

                        if (rx_sync_2 == 1'b1) begin
                            rx_data <= data_buffer;
                            rx_valid <= 1'b1;
                        end
                    end
                    else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    clock_count <= 0;
                end

            endcase
        end
    end

endmodule