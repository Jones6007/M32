# Milestone 1 Core Notes

This document describes the current minimal core slice. It is intentionally small
and exists to create a runnable baseline before pipeline, CSR, AXI, RV32M, and
RV32C work starts.

## Current Core

- File: `soc/rtl/core/m32_core.v`
- Style: single-cycle RV32I-oriented implementation
- Instruction memory: combinational local testbench memory
- Data memory: combinational read, byte-lane write local testbench memory
- Reset: synchronous active-low `rst_n`
- PC reset value: `m32_core.RESET_VECTOR`; the core parameter default and current
  local simulation testbenches use the target SoC reset vector `0x80000000`.
- Trap behavior: unsupported or illegal instruction raises `trap` and freezes PC
- Trap cause: `trap_cause` uses the low RISC-V `mcause` exception code values
  listed below. CSR state is not implemented yet.
- Instruction alignment: IALIGN=32 for Milestone 1 because RV32C fetch/decode is
  not implemented yet. Taken JAL/JALR/branch targets must be 4-byte aligned.
- Retire observation: `m32_core` exposes initial observation-only retire signals
  for PC, raw instruction, GPR writeback, memory metadata, and trap cause. This
  is a baseline for later Spike lockstep, not a lockstep implementation yet.

Implemented RV32I smoke coverage:

- `LUI`
- `AUIPC`
- `JAL`
- `JALR`
- conditional branches
- `FENCE` / `FENCE.I` as local-memory no-ops
- integer register-immediate ALU operations
- integer register-register ALU operations
- byte/halfword/word loads across byte lanes
- byte/halfword/word stores across byte lanes
- x0 write suppression
- signed/unsigned branch edge cases
- not-taken branch with misaligned target does not trap
- JAL/JALR link and bit-0 target masking
- JAL/JALR/taken branch instruction-address alignment trap indication
- basic misaligned halfword/word load/store trap path
- illegal opcode trap indication
- `ECALL` / `EBREAK` expected-trap baseline

Not implemented:

- RV32M
- RV32C
- CSR instructions
- interrupts
- exceptions beyond the current illegal/misaligned/ECALL/EBREAK trap indication
- AXI interfaces
- pipeline hazards
- Spike lockstep

## Test

Primary test:

```bash
make -C soc test-core
```

`test-core` runs every core regression test with both simulators:

- Icarus Verilog
- Verilator

The separate wait-state smoke for the instruction hold path, load-use, and
taken branch flush is:

```bash
make -C soc test-core-wait
```

This test also validates that a delayed load retires exactly once with the
expected writeback and memory metadata, and that a wrong-path store after a
taken branch does not retire.

Simulator-specific entry points:

```bash
make -C soc list-core-tests
make -C soc test-core-icarus
make -C soc test-core-verilator
make -C soc list-compliance-tests
make -C soc test-compliance
```

Core tests are discovered automatically from `sw/tests/core_*.S`:

- `core_trap_*.S`: expected-trap tests, run with `+expect_trap=1`
- other `core_*.S`: normal pass tests, expected to write `0x00000001` to `MAGIC_ADDR`

`core_pipeline_hazards.S` is the first Milestone 4-oriented baseline. It covers
back-to-back ALU dependencies, load-use, store address/data dependencies, and
taken branch/JAL/JALR flush behavior.

The pipeline/hazard control contract for future core refactors is maintained in
`soc/docs/core_pipeline_contract.md`.

Do not hand-maintain the test list in `soc/Makefile`; add or remove assembly
files using the naming convention above.

Local compliance-style tests live under `sw/compliance/rv32i/*.S` and share
`sw/compliance/env/m32_test.h`. They run with the same pass/fail ABI and both
simulators through:

```bash
make -C soc test-compliance
```

This suite is a local RV32I compliance-style harness for the current core. It is
not the official `riscv-arch-test` suite yet.

Current assembly tests:

- `sw/tests/core_smoke.S`
- `sw/tests/core_alu_imm.S`
- `sw/tests/core_alu_reg.S`
- `sw/tests/core_branch_jump.S`
- `sw/tests/core_branch_not_taken_misaligned.S`
- `sw/tests/core_fence_i.S`
- `sw/tests/core_load_store.S`
- `sw/tests/core_x0_auipc.S`
- `sw/tests/core_fence_jalr.S`
- `sw/tests/core_branch_edges.S`
- `sw/tests/core_load_store_lanes.S`
- `sw/tests/core_jump_link_edges.S`
- `sw/tests/core_trap_ecall.S`
- `sw/tests/core_trap_ebreak.S`
- `sw/tests/core_trap_misaligned_load.S`
- `sw/tests/core_trap_misaligned_store.S`
- `sw/tests/core_trap_misaligned_store_halfword.S`
- `sw/tests/core_trap_illegal.S`
- `sw/tests/core_trap_instr_misaligned_branch.S`
- `sw/tests/core_trap_instr_misaligned_jal.S`
- `sw/tests/core_trap_instr_misaligned_jalr.S`
- `sw/tests/core_trap_misaligned_halfword.S`

Current local compliance-style tests:

- `sw/compliance/rv32i/I-ALU-01.S`
- `sw/compliance/rv32i/I-BRANCH-01.S`
- `sw/compliance/rv32i/I-JAL-01.S`
- `sw/compliance/rv32i/I-LDST-01.S`
- `sw/compliance/rv32i/I-LUI-AUIPC-01.S`

Hex files are generated into `soc/build/tests/*.hex` by:

- `soc/scripts/asm_to_hex.sh`

The testbench loads generated hex files with `$readmemh` and selects the file
through `+hex=...`.

Expected-trap tests pass `+expect_trap=1`. In that mode, a core `trap` is a pass
condition and reaching the magic address is a failure.
They also pass `+expect_trap_cause=<code>` and must match `trap_cause`.
Expected-trap tests must not perform any data-memory write before the trap. The
testbench fails if `dmem_valid && dmem_we` is observed in expected-trap mode.
They must also trap at the faulting instruction PC. The testbench checks that
`imem_addr == trap_pc` when `trap` is observed.

Current trap cause baseline:

| Cause | Meaning | Covered by |
| --- | --- | --- |
| 0 | Instruction address misaligned | `core_trap_instr_misaligned_*` |
| 2 | Illegal instruction | `core_trap_illegal` |
| 3 | Breakpoint | `core_trap_ebreak` |
| 4 | Load address misaligned | `core_trap_misaligned_load`, `core_trap_misaligned_halfword` |
| 6 | Store address misaligned | `core_trap_misaligned_store`, `core_trap_misaligned_store_halfword` |
| 11 | ECALL from M-mode | `core_trap_ecall` |

## Pass / Fail Convention

For Milestone 1 simulation, firmware reports completion by storing to:

```text
MAGIC_ADDR = 0x80040ff0
```

Values:

- `0x00000001`: pass
- any other value: fail

The testbench also fails on timeout or core `trap`.

This magic address is a simulation convention only. It should be revisited once
the SoC memory map and firmware ABI are finalized.

## Current Regression Status

Last verified commands:

```bash
make -C soc lint
make -C soc test-compliance
make -C soc regress
```

Both Icarus and Verilator pass all current core and local compliance-style
tests.
