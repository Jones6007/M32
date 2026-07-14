# Dhrystone Benchmark

This document records the current bare-metal Dhrystone smoke benchmark setup.
The benchmark source is the local RISC-V tests Dhrystone core with M32
startup/runtime glue under `sw/benchmarks`.

The benchmark pass/fail path stores to `0x1000_1010`. The timed region stores
to `0x8004_0fe0` at start and `0x8004_0fe4` at stop; the UART testbench reports
cycles, retired instructions, and `cpi_x1000`.

## Make Targets

- `make -C soc bench-dhrystone-verilator DHRY_RUNS=500`
  runs the direct SoC configuration with `.text` in 16 KiB ITCM and
  `.rodata/.data/.bss` in 16 KiB DTCM.
- `make -C soc bench-dhrystone-axi-verilator DHRY_RUNS=500`
  runs the AXI-backed default benchmark configuration with `.vector` in Boot
  ROM and `.text/.rodata/.data/.bss` in AXI BRAM.
- `make -C soc fpga-dhrystone-flash-image DHRY_RUNS=500`
  builds a SPI flash boot image plus Boot ROM loader. The flash payload header
  describes `.text` copied to ITCM `0x8001_0000`, `.rodata/.data` copied to
  AXI BRAM `0x8004_2000`, `.bss` cleared in AXI BRAM, and `main` entered with
  the stack at the top of BRAM.
- `make -C soc fpga-dhrystone-flash-bit DHRY_RUNS=500`
  builds a PYNQ-Z2 bitstream with the Dhrystone flash Boot ROM loader.

Do not run the direct and AXI Dhrystone targets in parallel. They share
`soc/build/bench/dhrystone*.hex` output paths and intentionally rebuild those
images with different linker scripts and section lists.

## Current AXI Placement Comparison

All rows below were run with the AXI-backed SoC testbench, `DHRY_RUNS=500`, 16
KiB ITCM/DTCM available in `m32_soc_axi_top`, AXI prefetch effective limit set
to one entry, and AXI read arbitration using per-master response skid buffers.

| Configuration | Placement | Timed cycles | Retired | CPI |
| --- | --- | ---: | ---: | ---: |
| AXI TCM | `.vector` Boot ROM, `.text` ITCM, `.rodata/.data/.bss` DTCM | 940,003 | 456,502 | 2.059 |
| AXI ROM/BRAM | `.text` Boot ROM, `.rodata/.data/.bss` BRAM | 1,055,003 | 456,502 | 2.311 |
| AXI BRAM | `.vector` Boot ROM, `.text/.rodata/.data/.bss` BRAM | 997,503 | 456,502 | 2.185 |

The AXI TCM placement is currently the fastest because instruction fetch and
D-side string/structure loads avoid the shared AXI BRAM read path.

## FPGA SPI Flash Boot

The PYNQ-Z2 flash-boot Dhrystone flow keeps the FPGA Boot ROM small and puts
the benchmark payload in the Pmod SF3 SPI flash. On reset, the Boot ROM loader
reads the flash image header through XIP `0x2000_0000`, copies `.text` into
ITCM, copies `.rodata/.data` into AXI BRAM, clears `.bss` in AXI BRAM, sets the
stack pointer, and jumps to Dhrystone `main`.

The loader uses GPIO scratch register `0x1000_1010` for pass/fail and also has a local
trap handler that records `mcause/mepc/mtval` at `0x8004_0fd0..0x8004_0fd8`.
The current PYNQ-Z2 hardware run with `DHRY_RUNS=500` verified `PASS=1`,
`START=1`, `STOP=1`, and zero trap markers after booting from the Pmod SF3.

## Direct TCM Baseline

The direct SoC 16 KiB ITCM/DTCM run currently reports:

| Configuration | Timed cycles | Retired | CPI |
| --- | ---: | ---: | ---: |
| Direct TCM | 1,036,003 | 456,503 | 2.269 |

This is useful as a direct wrapper regression guard, but it is not an
apples-to-apples comparison against the AXI-backed top because the surrounding
front-end and memory routing differ.
