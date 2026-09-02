# innovus_pnr.tcl — BBQBADDIE Optimized (32GB / 16-Thread Ryzen 7 7700X)
# Match the Ryzen 7 7700X physical and logical thread bounds
setMultiCpuUsage -cpu 12 -localQueue true
set_global _enable_memory_saving true
set_global _enable_db_compaction true
set_global dbgAllowLargeDesign 0
set init_gsi_mode 1
set timing_use_pre_route_for_clocks 1

# Limit concurrent large steps (placement, CTS, route)
setMultiCpuUsage -step place_design -cpu 8
setMultiCpuUsage -step cts_design -cpu 8
setMultiCpuUsage -step route_design -cpu 6

# Disk swap prevention — kill run if RSS > 30GB
proc check_mem {} {
    set pid [pid]
    set rss [exec cat /proc/$pid/status | grep VmRSS | awk {print $2}]
    if {$rss > 30000000} { error "MEMORY LIMIT EXCEEDED: ${rss} kB" }
}
