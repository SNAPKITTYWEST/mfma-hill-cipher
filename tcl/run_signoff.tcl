# run_signoff.tcl — PrimeTime STA + Calibre DRC/LVS

# PrimeTime STA
set search_path "./netlist:/opt/tsmc/N6/PDK/digital/Front_End/verilog"
read_verilog ./netlist/mfma_hill_core_gated.v
link_design mfma_hill_core
read_sdc ./netlist/mfma_hill_core.sdc
read_parasitics -format spef ./mfma_hill_core.spef
set_operating_conditions -max WC_TYP -min BC_TYP
update_timing
report_timing -delay_type max -max_paths 50 > reports/sta_setup.rpt
report_timing -delay_type min -max_paths 50 > reports/sta_hold.rpt

# Calibre DRC/LVS (Run externally)
# calibre -drc -spice netlist.sp -gds mfma_hill_core.gds -rules tsmc_n6_drc.rul
# calibre -lvs -spice netlist.sp -gds mfma_hill_core.gds -rules tsmc_n6_lvs.rul
exit
