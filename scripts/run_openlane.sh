#!/usr/bin/env bash
set -euo pipefail

# OpenLane Docker Execution Flow (BBQBADDIE)
# Produces GDSII via open-source RTL-to-GDSII using Sky130 or ASAP7 PDK

PROJECT_ROOT=$(pwd)
mkdir -p logs netlist reports gds

echo "[*] Initializing OpenLane flow (Sky130/ASAP7 PDK)..."

docker run --rm -v $(pwd):/openlane/design/mfma_hill \
    -v $($PWD/files):/openlane/common_data \
    siliconassure/openlane:latest \
    flow.tcl -design mfma_hill -tag local_build -interactive

# Inside interactive OpenLane TCL shell:
# package require openlane
# prep -design mfma_hill -tag local_build -verilog ./netlist/mfma_hill_core.v
# run_synthesis
# run_floorplan
# run_placement
# run_routing
# run_gdsii

echo "[+] OpenLane flow complete."
