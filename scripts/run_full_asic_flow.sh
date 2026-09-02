#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT=$(pwd)
mkdir -p logs netlist reports gds

echo "[*] Initializing BBQBADDIE EDA Pipeline (Ryzen 7 7700X, 32GB RAM)..."

# --- Synopsys DC Synthesis ---
echo "[*] Running DC Synthesis..."
cat > synopsys_dc.tcl <<'EOF'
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

set_app_var host_max_memory 28672
set_app_var compile_enable_constant_propagation_with_no_boundary_optimization true
set_app_var compile_preserve_sync_resets true
set_app_var hdlin_enable_sv_assertions true
app_set_control -type license -name wait -value true
app_set_control -type license -name queue -value true
set_app_var early_timing_validation true

compile_ultra -gate_clock -no_autoungroup -area_effort high

report_area > reports/area.rpt
report_timing > reports/timing.rpt
report_power > reports/power.rpt

write_verilog -hierarchy -output ./netlist/mfma_hill_core_gated.v
write_sdc ./netlist/mfma_hill_core.sdc
exit
EOF

dc_shell -64 -topo -jobs 12 -f synopsys_dc.tcl 2>&1 | tee logs/dc_synthesis.log

if [ ${PIPESTATUS[0]} -ne 0 ]; then
    echo "DC FAILED — check logs/dc_synthesis.log for license/memory/timing errors"
    exit 1
fi

# --- Cadence Innovus P&R ---
echo "[*] Running Innovus P&R and Stream Out..."
cat > innovus_pnr.tcl <<'EOF'
import_designs -format verilog ./netlist/mfma_hill_core_gated.v
current_design mfma_hill_core
link_designs
read_sdc ./netlist/mfma_hill_core.sdc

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
EOF

innovus -files innovus_pnr.tcl -no_gui -log logs/innovus_pnr.log -overwrite

if [ $? -ne 0 ]; then
    echo "INNOVUS FAILED — check logs/innovus_pnr.log for OOM or DRC errors"
    exit 1
fi

echo "[+] Pipeline Complete. GDSII located at: ${PROJECT_ROOT}/gds/mfma_hill_core.gds"
