# innovus_pnr.tcl — Run: innovus -files pnr.tcl -no_gui -log pnr.log
# Host: 32 GB RAM, 16 Threads (Ryzen 7 7700X)

import_designs -format verilog ./netlist/mfma_hill_core_gated.v
current_design mfma_hill_core
link_designs

read_sdc ./netlist/mfma_hill_core.sdc

# Memory guardrails — CRITICAL for 32GB
setMultiCpuUsage -cpu 12 -localQueue true
set_global _enable_memory_saving true
set_global _enable_db_compaction true
set_global dbgAllowLargeDesign 0
set init_gsi_mode 1
set timing_use_pre_route_for_clocks 1

initialize_floorplan -core_margins 10 10 10 10 -site core_site -row_core_ratio 1.0 -aspect_ratio 1.0 -core_utilization 0.70

place_design -pre_place_opt -congestion_effort high
place_design -post_place_opt -timing_driven -effort high

create_cts_spec -name cts_spec -clk_nets {clk} -buf_list {CLKBUF_X1 CLKBUF_X2} -max_skew 0.05 -max_transition 0.15
clock_opt_design -spec cts_spec

route_design -global_detail -bottom_routing_layer M1 -top_routing_layer M10 -congestion_effort high
opt_design -post_route -timing -setup -hold -drv

verify_geometry
verify_connectivity

stream_out ./gds/mfma_hill_core.gds \
    -map_file /opt/tsmc/N6/PDK/techfile/tsmc_n6_gdsii.map \
    -units 1000 -mode ALL -top_cell mfma_hill_core \
    -lib_name MFMA_HILL_LIB -structure_name mfma_hill_core \
    -output_out_of_bound_cells true

report_qor > reports/qor_final.rpt
report_timing -max_paths 100 > reports/timing_final.rpt
report_power > reports/power_final.rpt
exit
