set script_dir [file dirname [info script]]
set m32_root [file normalize [file join $script_dir ../..]]
set default_bit [file normalize [file join $m32_root build/fpga/pynq_z2/m32_pynq_z2.bit]]

set bit_file $default_bit
if {[info exists ::env(M32_PYNQ_Z2_BIT)] && $::env(M32_PYNQ_Z2_BIT) ne ""} {
    set bit_file [file normalize $::env(M32_PYNQ_Z2_BIT)]
}
if {![file exists $bit_file]} {
    error "PYNQ-Z2 bitstream not found: $bit_file"
}

open_hw_manager
connect_hw_server -allow_non_jtag

set selected_device ""
foreach target [get_hw_targets] {
    puts "Checking hardware target: $target"
    current_hw_target $target
    if {[catch {open_hw_target} msg]} {
        puts "Skipping hardware target without FPGA device: $msg"
        catch {close_hw_target}
        continue
    }

    set devices [get_hw_devices xc7z020*]
    if {[llength $devices] > 0} {
        set selected_device [lindex $devices 0]
        break
    }

    close_hw_target
}

if {$selected_device eq ""} {
    error "No xc7z020 hardware device found. Use the PYNQ-Z2 onboard USB-JTAG to program the FPGA; HS2 on PMOD user JTAG cannot load the bitstream."
}

set device $selected_device
current_hw_device $device
refresh_hw_device -update_hw_probes false $device
set_property PROGRAM.FILE $bit_file $device
program_hw_devices $device
puts "Programmed PYNQ-Z2 bitstream: $bit_file"

close_hw_manager
