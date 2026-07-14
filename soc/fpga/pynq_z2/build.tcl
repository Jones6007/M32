set script_dir [file dirname [info script]]
set m32_root [file normalize [file join $script_dir ../..]]
set build_dir [file normalize [file join $m32_root build/fpga/pynq_z2]]

file mkdir $build_dir
create_project -force m32_pynq_z2 $build_dir -part xc7z020clg400-1
set_property target_language Verilog [current_project]

source [file join $script_dir m32_pynq_z2_files.tcl]

set generic_args {}
foreach {env_name generic_name} {
    M32_PYNQ_Z2_ROM_INIT_HEX ROM_INIT_FILE
    M32_PYNQ_Z2_ITCM_INIT_HEX ITCM_INIT_FILE
    M32_PYNQ_Z2_DTCM_INIT_HEX DTCM_INIT_FILE
    M32_PYNQ_Z2_BRAM_INIT_HEX BRAM_INIT_FILE
    M32_PYNQ_Z2_ENABLE_DEBUG ENABLE_DEBUG
} {
    if {[info exists ::env($env_name)] && $::env($env_name) ne ""} {
        lappend generic_args "$generic_name=$::env($env_name)"
        puts "M32 init: $generic_name=$::env($env_name)"
    }
}
if {[llength $generic_args] > 0} {
    set_property generic $generic_args [current_fileset]
}

synth_design -top m32_pynq_z2_top -part xc7z020clg400-1
set jtag_tck_nets [get_nets -quiet jtag_tck_IBUF]
if {[llength $jtag_tck_nets] > 0} {
    set_property CLOCK_DEDICATED_ROUTE FALSE $jtag_tck_nets
} else {
    puts "WARNING: jtag_tck_IBUF net not found; TCK CLOCK_DEDICATED_ROUTE override not applied."
}
# Non-project-mode equivalent of the Performance_Explore implementation
# strategy: explore logic optimization, timing-focused placement, aggressive
# physical optimization, and aggressive routing before post-route recovery.
opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive Explore
route_design -directive AggressiveExplore
# Vivado 2024.2's multithreaded post-route phys_opt_design segfaults on this
# netlist; force single-threaded phys_opt for the recovery passes. It is slower
# but reliable and reaches the same closure (setup WNS +0.003 ns).
set_param general.maxThreads 1
phys_opt_design -directive Explore
# The 50 MHz closure margin is a few tens of ps and route-dominated; when a
# build lands slightly negative, additional post-route phys_opt passes usually
# recover it. Iterate until setup WNS is non-negative (bounded).
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
for {set pass 0} {$wns < 0 && $pass < 3} {incr pass} {
    puts "INFO: setup WNS=$wns after pass $pass; running phys_opt recovery"
    phys_opt_design -directive Explore
    set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
}
puts "INFO: final setup WNS=$wns"
report_timing_summary -file [file join $build_dir timing_summary.rpt]
report_utilization -file [file join $build_dir utilization.rpt]
report_drc -file [file join $build_dir drc.rpt]
write_checkpoint -force [file join $build_dir routed.dcp]
if {[catch {write_mem_info -force [file join $build_dir m32_pynq_z2.mmi]} msg]} {
    puts "WARNING: write_mem_info failed: $msg"
    puts "WARNING: Boot ROM bitstream patching needs XPM/processor memory metadata."
}
write_bitstream -force [file join $build_dir m32_pynq_z2.bit]
