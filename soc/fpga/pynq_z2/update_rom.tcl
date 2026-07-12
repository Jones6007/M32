set required_env {
    M32_PYNQ_Z2_MEMINFO
    M32_PYNQ_Z2_DATA
    M32_PYNQ_Z2_BIT_IN
    M32_PYNQ_Z2_BIT_OUT
    M32_PYNQ_Z2_PROC
}

foreach env_name $required_env {
    if {![info exists ::env($env_name)] || $::env($env_name) eq ""} {
        error "Missing required environment variable: $env_name"
    }
}

set meminfo [file normalize $::env(M32_PYNQ_Z2_MEMINFO)]
set data_file [file normalize $::env(M32_PYNQ_Z2_DATA)]
set bit_in [file normalize $::env(M32_PYNQ_Z2_BIT_IN)]
set bit_out [file normalize $::env(M32_PYNQ_Z2_BIT_OUT)]
set proc_path $::env(M32_PYNQ_Z2_PROC)

foreach path [list $meminfo $data_file $bit_in] {
    if {![file exists $path]} {
        error "Required input file does not exist: $path"
    }
}

file mkdir [file dirname $bit_out]

set cmd [list updatemem \
    -meminfo $meminfo \
    -data $data_file \
    -bit $bit_in \
    -proc $proc_path \
    -out $bit_out \
    -force]

puts "Running: $cmd"
exec {*}$cmd
puts "Updated PYNQ-Z2 bitstream: $bit_out"
