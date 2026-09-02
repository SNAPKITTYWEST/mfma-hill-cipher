# artix7_constraints.xdc — Artix-7 XC7A100T Pin Constraints
# Clock: 100 MHz differential input
create_clock -name sys_clk -period 10.000 [get_ports clk]
set_property PACKAGE_PIN N15 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

# Status LEDs
set_property PACKAGE_PIN N16 [get_ports status_leds[0]]
set_property IOSTANDARD LVCMOS33 [get_ports status_leds[0]]
set_property PACKAGE_PIN R16 [get_ports status_leds[1]]
set_property IOSTANDARD LVCMOS33 [get_ports status_leds[1]]
set_property PACKAGE_PIN T9 [get_ports status_leds[2]]
set_property IOSTANDARD LVCMOS33 [get_ports status_leds[2]]
set_property PACKAGE_PIN T10 [get_ports status_leds[3]]
set_property IOSTANDARD LVCMOS33 [get_ports status_leds[3]]

# Reset Button
set_property PACKAGE_PIN P16 [get_ports rst_btn]
set_property IOSTANDARD LVCMOS33 [get_ports rst_btn]

# DSP48E1 Placement Constraints
set_property LOC DSP48E1_X0Y0 [get_cells u_dsp_unit/u_dsp48e1]

# BRAM Placement Constraints
set_property LOC RAMB36_X0Y0 [get_cells u_inst_mem/mem_reg*]
