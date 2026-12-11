# ------------------------------------------------------------
# Timing constraints for FrenzyRemastered (DE1-SoC / DE10-Standard, 50 MHz)
#
# The project had no .sdc file, so Quartus timed everything against its default
# 1 ns clock and never tried to make the design meet 50 MHz. The last report
# in output_files shows CLOCK_50 Fmax = 21.4 MHz, i.e. real logic paths took
# about twice the 20 ns clock period.
# ------------------------------------------------------------
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# The VGA pixel clock is a divide-by-two register driven from CLOCK_50
# (vga_controller.v). Declare it so paths between the two clocks are timed
# as a 2:1 relationship instead of as unrelated clocks.
create_generated_clock -name pixel_clk -source [get_ports {CLOCK_50}] -divide_by 2 [get_registers {vga_controller:VGA|pixel_clk}]

derive_clock_uncertainty

# Push buttons, switches and the joystick UART line are asynchronous inputs and
# are re-synchronised in logic; the VGA and LED pins are plain outputs.
set_false_path -from [get_ports {KEY[*] SW[*] joystick_uart_rx}]
set_false_path -to   [get_ports {VGA_* LEDR[*]}]
