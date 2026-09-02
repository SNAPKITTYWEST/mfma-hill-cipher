#!/bin/bash
# Synopsys DC NXT — 16 Threads, 28GB Cap, License Queue
export SNPSLMD_LICENSE_FILE=27000@license-server
export DC_NXT_ENABLE_MULTI_THREADING=1

dc_shell -64 -topo -jobs 12 \
    -x "set_app_var host_max_memory 28672" \
    -f synth.tcl \
    2>&1 | tee logs/dc_$(date +%F_%H%M).log

if [ ${PIPESTATUS[0]} -ne 0 ]; then
    echo "DC FAILED — check log for license/memory/timing errors"
    exit 1
fi
