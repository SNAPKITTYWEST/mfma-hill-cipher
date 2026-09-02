# vivado_synth.tcl — Vivado Synthesis for BYECODE Artix-7
# Target: XC7A100TCSG324-1
# Usage: vivado -mode batch -source vivado_synth.tcl

read_verilog -sv { \
    byecode_artix7_core.sv \
    byecode_dsp_mac.sv \
    byecode_bram.sv \
    artix7_byecode_top.sv \
}

read_xdc artix7_constraints.xdc

synth_design -top artix7_byecode_top -part xc7a100tcsg324-1
opt_design
place_design
route_design

# Resource Reports
report_utilization -file reports/utilization.rpt
report_timing -file reports/timing.rpt
report_power -file reports/power.rpt

# Bitstream
write_bitstream -force build/byecode_core.bit
