# M32 Software

Firmware, linker scripts, startup code, and bare-metal tests will live here.

The first software milestone should define:

- Reset handler
- Linker script
- ELF to memory image flow
- Simulation pass/fail convention

Current Milestone 1 smoke files:

- `tests/core_*.S`: hand-written RV32I regression programs
- generated build hex is the regression source of truth

Naming convention:

- `core_trap_*.S`: expected-trap tests
- other `core_*.S`: normal pass tests

Generated hex files are produced by `soc/scripts/asm_to_hex.sh` under
`soc/build/tests/`.

The current simulation pass/fail convention uses a store to `0x80040ff0`.
Expected-trap tests use the testbench `+expect_trap=1` plusarg instead of the
magic-address pass path.

Current Milestone 3 firmware smoke:

- `firmware/uart_hello.S` writes `M32 SoC\n` to UART TXDATA at `0x10000000`.
- The same magic-address pass convention terminates the SoC simulation.
- `make -C soc test-sw` runs the firmware with both Icarus and Verilator.
