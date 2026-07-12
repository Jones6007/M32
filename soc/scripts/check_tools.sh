#!/usr/bin/env bash
set -euo pipefail

missing=0

check_tool() {
    local tool="$1"
    shift

    if command -v "$tool" >/dev/null 2>&1; then
        local output
        output="$("$tool" "$@" 2>&1 | head -n 1 || true)"
        printf '%-22s %s\n' "$tool" "$output"
    else
        printf '%-22s %s\n' "$tool" "MISSING"
        missing=1
    fi
}

check_tool verilator --version
check_tool iverilog -V
check_tool vvp -V
check_tool spike -h
check_tool sail_riscv_sim --version
check_tool riscv-none-elf-gcc --version
check_tool bundle --version
check_tool vivado -version

exit "$missing"
