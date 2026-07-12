# M32 SoC

M32 is a single-issue, 3-stage RISC-V (RV32IM_Zicsr_Zifencei + Zce) machine-mode
SoC with a RISC-V Debug v0.13.2 module, targeting the TUL PYNQ-Z2 board
(Zynq-7020, 50 MHz fabric clock). CoreMark/MHz = 2.188 (TCM-resident, measured
on board).

## Where to start

- **User manual (PDF, English / 繁體中文)** — `docs-pdf/` in a packaged
  delivery, or the HTML sources in `soc/docs/manual/`. It covers hardware
  wiring, building the bitstream, programming the board, the SDK
  (bare-metal + FreeRTOS + CoreMark), flash boot images, and OpenOCD/GDB
  debugging.
- `soc/README.md` and `soc/docs/` — design-level documentation
  (memory map, pipeline contract, roadmap, benchmarks).

## Quick commands

```bash
make -C soc check-tools                            # verify the toolchain
make -C soc fpga-freertos-demo-flash-debug-bit     # bitstream (CRC boot ROM + debug)
make -C soc fpga-pynq-z2-program                   # configure the FPGA
make -C soc fpga-freertos-demo-flash-image fpga-freertos-demo-flash-program
make -C soc regress                                # full simulation regression
```

## Packaging a delivery

```bash
soc/scripts/make_delivery.sh          # builds PDFs and m32-<version>.tar.bz2
```

## License

Copyright © 2026 WiSilicon. Licensed under the Apache License, Version 2.0 —
see `LICENSE`. Third-party notices: `NOTICE`.
