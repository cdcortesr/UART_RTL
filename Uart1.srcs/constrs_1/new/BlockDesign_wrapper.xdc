set_property PACKAGE_PIN W13 [get_ports ext_reset_in_0]
set_property PACKAGE_PIN W8 [get_ports rx_serial_p_0]

set_property IOSTANDARD LVCMOS18 [get_ports rx_serial_p_0]
set_property IOSTANDARD LVCMOS18 [get_ports tx_serial_p_0]
set_property IOSTANDARD LVCMOS18 [get_ports clk_in1_0]
set_property IOSTANDARD LVCMOS18 [get_ports ext_reset_in_0]
# Reapply the DDR4 IP's impedance after its I/O standards are established.
set_property OUTPUT_IMPEDANCE RDRV_40_40 [get_ports -filter {NAME =~ C0_DDR4_0* && (IOSTANDARD == POD12_DCI || IOSTANDARD == SSTL12_DCI)}]
create_clock -period 10.000 [get_ports clk_in1_0]
set_input_jitter [get_clocks -of_objects [get_ports clk_in1_0]] 0.100
set_property CONFIG_MODE SPIx2 [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]


set_false_path -from [get_ports ext_reset_in_0]

set_property PACKAGE_PIN W9 [get_ports tx_serial_p_0]
set_property PACKAGE_PIN E19 [get_ports clk_in1_0]


