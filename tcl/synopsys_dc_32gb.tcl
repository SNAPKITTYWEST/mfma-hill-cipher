# synopsys_dc.tcl — BBQBADDIE Optimized (32GB / 16-Thread Ryzen 7 7700X)
# Cap host memory to safe physical + swap bounds (~28 GB out of 32 GB)
set_app_var host_max_memory 28672
set_app_var compile_enable_constant_propagation_with_no_boundary_optimization true
set_app_var compile_preserve_sync_resets true
set_app_var hdlin_enable_sv_assertions true
app_set_control -type license -name wait -value true
app_set_control -type license -name queue -value true
set_app_var early_timing_validation true
set_app_var compile_ultra_no_autoungroup false
