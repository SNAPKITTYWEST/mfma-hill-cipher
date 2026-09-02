#!/bin/bash
# Cadence Innovus — 12 Threads (leave 4 for OS/DB compression), Compressed DB
export CDS_LIC_FILE=5280@license-server
export INNOVUS_NO_GUI=1

# Optional: cgroup v2 memory limit (requires sudo setup once):
# sudo cgcreate -g memory:/innovus_32gb
# sudo cgset -r memory.max=32G /innovus_32gb
# cgexec -g memory:/innovus_32gb innovus -files innovus_pnr.tcl -no_gui -log logs/innovus_$(date +%F_%H%M).log

innovus -files innovus_pnr.tcl -no_gui -log logs/innovus_$(date +%F_%H%M).log -overwrite

if [ $? -ne 0 ]; then
    echo "INNOVUS FAILED — check logs/innovus_*.log for OOM or DRC errors"
    exit 1
fi
