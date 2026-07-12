# M32 SoC

This directory contains the RTL, simulation, scripts, and SoC documentation for M32.

Start with:

```bash
make -C soc check-tools
make -C soc check-arch-test
make -C soc arch-test-plan
make -C soc generate-arch-tests
make -C soc lint
make -C soc test-retire-trace
make -C soc test-spike-retire-prefix
make -C soc test-spike-lockstep
make -C soc test-spike-lockstep-mc
make -C soc test-core
make -C soc test-csr
make -C soc test-m
make -C soc test-c
make -C soc test-compliance
make -C soc test-axi
make -C soc test-sw
make -C soc test-sw-axi
make -C soc regress
```

The make targets are intended to stay stable as the core grows from local-memory
simulation toward a full SoC.

Current status:

- Milestone 0 skeleton is complete.
- Milestone 1 established the original RV32I local-memory smoke core and
  testbench baseline.
- Milestone 4 is complete for RTL: `m32_core` is now a single-issue 3-stage
  IF / ID-EX / WB-commit pipeline with WB-based retire metadata, hazard/flush
  coverage, RV32M/RV32C re-enabled, and multicycle radix-4 divide/remainder.
  See `docs/m4_pipeline_plan.md` for the implementation evidence.
- Milestone 5 is complete for the current Machine-mode scope: CSR/trap,
  Zicsr instruction semantics, software/timer interrupt delivery, and
  CLINT-backed firmware interrupt smoke are implemented and covered.
- Milestone 6 is complete for the current RV32IM_Zicsr_Zifencei_Zca scope:
  RV32M multiply/divide and the RV32C/Zca compressed instruction set are
  implemented, including cross-word fetch, `c.ebreak`, and reserved/hint
  coverage.
- Milestone 7 is complete for the current local-core scope: Spike lockstep
  covers local RV32I normal and expected-trap tests, RV32M, RV32C/Zca, and a
  Spike-compatible Zicsr CSR semantics smoke. Broader privileged trap-handler
  signoff remains future work because the current bare Spike flow stops at
  Machine ECALL instead of executing the local handler path.
- Run `make -C soc test-core` for the current core regression, including the
  pipeline hazard/flush baseline.
- Run `make -C soc test-retire-trace` to generate parsed core retire traces
  from Icarus and Verilator for normal and trap smoke paths, and require both
  traces to match.
- Run `make -C soc test-spike-retire-prefix` to compare the `core_alu_imm`
  M32 retire prefix against Spike at the target `0x8000_0000` text base.
- Run `make -C soc test-spike-lockstep` to compare all local RV32I `core_*.S`
  tests against Spike retired commits, including PC, raw instruction, integer
  writeback, memory access metadata, store data, and trap cause.
- Run `make -C soc test-spike-lockstep-csr` to compare the Spike-compatible
  Zicsr CSR semantics smoke against Spike retired commits.
- Run `make -C soc test-spike-lockstep-mc` to compare the current RV32M and
  RV32C/Zca tests against Spike.
- Run `make -C soc test-ifetch` for the standalone instruction fetch buffer
  back-to-back/stall/flush smoke test.
- Run `make -C soc test-ifetch-prefetch` for the standalone instruction
  prefetch buffer fill/hit/replay/redirect/flush smoke test.
- Run `make -C soc test-ifetch-axi` for the standalone instruction fetch AXI
  read adapter back-to-back/stall/error smoke test.
- Run `make -C soc test-core-wait` for the core instruction hold wait-state,
  load-use, branch flush smoke test, and initial retire metadata checks.
- Run `make -C soc test-csr` for the current Machine-mode CSR, trap entry,
  `MRET`, and core-level machine timer interrupt smoke tests.
- Run `make -C soc test-m` for the RV32M multiply/divide smoke tests,
  including multicycle divide/remainder.
- Run `make -C soc test-c` for the current RV32C/Zca smoke tests, including
  compressed reserved/hint behavior.
- See `docs/core_pipeline_contract.md` for the current pipeline/hazard control
  contract implemented by the 3-stage core.
- Run `make -C soc test-compliance` for the local RV32I compliance-style suite.
- Run `make -C soc test-axi` for the current AXI4-Lite UART, BRAM, ROM, CLINT,
  interconnect, and LSU adapter protocol smoke tests, including BRAM/ROM
  back-to-back reads, BRAM/CLINT back-to-back writes, CLINT back-to-back reads,
  2-master read arbitration with per-master response skid buffering, and
  standalone ROM/BRAM/UART 3x1 decode.
- Run `make -C soc test-sw` for the current SoC UART firmware smoke test.
  The direct TCM/prefetch `uart_hello` path uses
  `SOC_DIRECT_FW_MAX_CYCLES=25` by default as a performance regression guard.
- Run `make -C soc test-sw-axi` for the AXI-backed SoC firmware smoke tests.
  Reset fetch goes through the prefetch buffer and Boot ROM; the top also
  decodes 16 KiB ITCM before the I-side AXI adapter and 16 KiB DTCM before the
  LSU AXI adapter. Non-TCM accesses use the front CLINT/rest decode plus the
  ROM/BRAM/UART AXI decode. This target covers UART plus CLINT-backed
  software/timer interrupt firmware; UART uses `SOC_AXI_FW_MAX_CYCLES=80` by
  default as a performance regression guard.
- Run `make -C soc fpga-pynq-z2-bit` to build the PYNQ-Z2 PL bitstream. The
  target uses a 50 MHz RISC-V clock derived from the 125 MHz board clock,
  UART TX/RX on PMOD pins Y18/Y19 at 115200 8N1, and GPIO-mapped LEDs,
  switches, and buttons. The default build initializes Boot ROM with
  `FPGA_FW=uart_hello`; override `FPGA_FW` to select another firmware hex. See
  `docs/fpga_pynq_z2.md`.
- Run `make -C soc fpga-pynq-z2-program` to program the existing PYNQ-Z2
  bitstream over JTAG.
- Run `make -C soc bench-dhrystone-verilator` for the direct 16 KiB
  ITCM/DTCM Dhrystone configuration. Run
  `make -C soc bench-dhrystone-axi-verilator` for the AXI-backed vector-in-ROM
  plus BRAM configuration. See `docs/dhrystone.md` for the current AXI
  placement comparison.
- The official `riscv-arch-test` suite is present as
  `soc/third_party/riscv-arch-test`.
- Run `make -C soc check-arch-test` to verify the official submodule checkout.
- Run `make -C soc arch-test-plan` to print the drafted ACT4 generation command.
- Run `make -C soc generate-arch-tests` to generate official ACT4 ELFs in
  `soc/build` using a copied work tree, leaving the submodule clean.
- After ACT4 ELFs exist, run `make -C soc test-arch-generated` to convert and
  execute the generated RV32I tests with both Icarus and Verilator.
- The first Milestone 3 slices include `m32_soc_top`, `m32_soc_axi_top`, a
  memory-mapped UART at `0x1000_0000`, `m32_uart_axi`, `m32_axi_bram`,
  `m32_axi_rom`, `m32_tcm`, `m32_clint_axi`, `m32_lsu_axi_adapter`,
  `m32_ifetch_buffer`, `m32_ifetch_prefetch_buffer`, `m32_ifetch_axi_adapter`,
  `m32_axi_read_arbiter_2x1`, `m32_axi_interconnect_2x1`,
  `m32_axi_interconnect_3x1`, and `sw/firmware/uart_hello.S`.
- `m32_soc_axi_top` provides core-local 16 KiB ITCM at `0x8001_0000` and 16
  KiB DTCM at `0x8002_0000`. Instruction fetches outside ITCM use
  `m32_ifetch_prefetch_buffer`, `m32_ifetch_axi_adapter`, and the shared
  ROM/BRAM read path. Data accesses outside DTCM route through CLINT at
  `0x0200_0000`, ROM at `0x8000_0000`, BRAM at `0x8004_0000`, and UART at
  `0x1000_0000`. The AXI-backed firmware smoke pass magic is at
  `0x8004_0ff0`.
- `m32_tcm` provides a core-local one-cycle response memory path. The direct
  and AXI-backed SoC wrappers both use it for 16 KiB ITCM/DTCM storage, and
  instruction fetches pass through `m32_ifetch_prefetch_buffer` before reaching
  ITCM or the AXI adapter. The prefetch buffer bypasses same-cycle memory
  responses and issues the next sequential request in the same cycle, so
  synchronous ITCM has steady-state one-instruction-per-cycle delivery for
  straight-line code after initial fill. `test-tcm` covers byte strobes and
  response backpressure. The core now holds an accepted instruction response
  across D-side load/store wait states.
- `m32_core` exposes observation-only retire signals used by the Spike
  lockstep regression. `test-core-wait` validates the delayed-load retire
  writeback and memory metadata, and checks that a wrong-path store does not
  retire.
- `m32_core` has a Machine-mode CSR baseline for `mstatus`, `mie`, `mtvec`,
  `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`, and `minstret`.
  `test-csr` runs trap-to-handler mode tests for CSR read/write, Zicsr
  instruction semantics, `ECALL`, `MRET`, and a core-level machine timer
  interrupt input. `test-spike-lockstep-csr` compares the Spike-compatible
  Zicsr smoke path. `m32_clint_axi` provides `msip`, `mtimecmp`, and `mtime`;
  MSIP and MTIP are wired into the AXI-backed SoC top core interrupt inputs,
  and `sw/firmware/clint_interrupts.S` covers CLINT-backed software/timer
  interrupt firmware smoke through `test-sw-axi`.
- `m32_core` implements RV32M multiply/divide operations and an opt-in RV32C
  decode baseline for compressed arithmetic/control flow plus word load/store
  forms. `test-m` and `test-c` cover the current baseline, and
  `test-spike-lockstep-mc` compares both paths against Spike. RV32C
  cross-word 32-bit instruction fetch and `c.ebreak` trap behavior are covered.
- `m32_ifetch_axi_adapter` is a read-only AXI4-Lite master for the instruction
  fetch path. It is unit-tested and connected in the AXI-backed SoC top through
  `m32_axi_read_arbiter_2x1` for non-ITCM fetches.
- `m32_ifetch_prefetch_buffer` is a 2-entry instruction prefetch buffer. It is
  unit-tested and wired into both the direct and AXI-backed SoC tops. The AXI
  top limits speculative prefetch fill to one entry to reduce shared BRAM
  read-port contention while preserving a second physical FIFO slot for
  returned responses. Direct `uart_hello` runs in 24 cycles and is guarded by
  `SOC_DIRECT_FW_MAX_CYCLES=25`; AXI `uart_hello` currently runs in about 71
  cycles and is guarded by `SOC_AXI_FW_MAX_CYCLES=80`.
