# synth.tcl — Run: dc_shell -64 -topo -jobs 12 -f synth.tcl
# Host: 32 GB RAM, 8C/16T (Ryzen 7 7700X)
# Policy: Zero disk swap, compressed DB, license wait

set search_path ".:/opt/tsmc/N6/PDK/digital/Front_End/verilog"
set link_path "* tsmc_n6_typ.db tsmc_n6_wc.db tsmc_n6_bc.db"

read_verilog ./mfma_hill_core.sv
current_design mfma_hill_core
link

create_clock -name clk -period 3.33 [get_ports clk]
set_clock_uncertainty 0.15 [get_clocks clk]
set_input_delay 1.0 -clock clk [all_inputs]
set_output_delay 1.0 -clock clk [all_outputs]
set_driving_cell BUF_X1 [all_inputs]
set_load 0.05 [all_outputs]

set_flatten -effort high
compile_ultra -gate_clock -no_autoungroup -area_effort high

report_area > reports/area.rpt
report_timing > reports/timing.rpt
report_power > reports/power.rpt

write_verilog -hierarchy -output ./netlist/mfma_hill_core_gated.v
write_sdc ./netlist/mfma_hill_core.sdc
exit
