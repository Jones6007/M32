# Milestone 4 Pipeline Implementation Plan

This document tracks the real Milestone 4 work. The RTL pipeline rewrite is
complete as of this update; the notes below describe the implemented shape,
the verification that was run, and remaining non-blocking timing/coverage risks.

## Target Shape

- 3-stage, single-issue in-order core:
  - IF: PC generation, instruction request, instruction response capture, basic
    redirect handling.
  - ID/EX: decode, register read, immediate generation, ALU/branch/CSR request
    generation.
  - WB/Commit: writeback, CSR write commit, trap/interrupt commit, retire trace
    emission.
- Precise retire boundary: all Spike lockstep metadata must come from the
  commit stage.
- One instruction retires per cycle when there are no fetch, memory, CSR/trap,
  or multicycle stalls.

## Required Invariants

- Wrong-path instructions must not write GPR, CSR, or memory and must not retire.
- Load-use hazards must stall or forward correctly.
- Store address and store data dependencies must stall or forward correctly.
- Branch/JAL/JALR redirect must flush younger instructions.
- Trap and interrupt entry must be precise at commit.
- `mret` must redirect from commit and flush younger instructions.
- Existing IF/D-side valid/ready behavior must remain compatible with direct
  testbenches and AXI-backed SoC top.
- Retire trace fields must remain stable enough for Spike lockstep:
  PC, instruction, GPR writeback, memory metadata, store data, trap flag, and
  trap cause.

## Suggested Implementation Slices

1. [done] Split `m32_core` internals into explicit IF, ID/EX, and WB/commit state while
   keeping RV32I only and preserving existing ports.
2. [done] Move GPR writeback and retire trace emission exclusively to WB/commit.
3. [done] Add branch/JAL/JALR redirect flush and rerun `test-core`, `test-core-wait`,
   `test-retire-trace`, and `test-spike-lockstep`.
4. [done] Add D-side load/store stall handling at the pipeline level and rerun local
   load/store, hazard, and AXI-backed firmware tests.
5. [done] Re-enable machine CSR/trap/MRET/timer behavior through commit and rerun
   `test-csr`.
6. [done] Re-enable RV32M baseline and move divide/remainder to a multicycle
   radix-4 divider.
7. [done] Re-enable RV32C fetch/decode path and cross-word instruction assembly, then
   rerun `test-c` and `test-spike-lockstep-mc`.
8. [done] Only after all above pass, mark Milestone 4 as complete for RTL, then revisit
   M5/M6/M7 completion criteria.

## Minimum Verification Before Marking M4 Complete

```bash
make -C soc lint
make -C soc test-core-wait
make -C soc test-core
make -C soc test-retire-trace
make -C soc test-spike-lockstep
make -C soc test-csr
make -C soc test-m
make -C soc test-c
make -C soc test-spike-lockstep-mc
make -C soc test-sw-axi
```

## Current Gaps

- No blocking Milestone 4 RTL gaps are currently known.
- RV32M divide/remainder now uses a multicycle radix-4 divider. Functional
  coverage exists through local RV32M smoke, local compliance-style tests, and
  official `riscv-arch-test` M-div/M-divu/M-rem/M-remu tests. A small dedicated
  local divider stall/hazard stress test would still be useful as a non-blocking
  regression hardening item.
- RV32C support remains controlled by `ENABLE_RVC`, with cross-word 32-bit
  instruction assembly implemented in IF.
- Spike lockstep covers local retire streams, including RV32M/RV32C tests and
  expected trap records. Complete trap-handler architectural signoff remains a
  broader verification item for later milestones.

## Completion Evidence

The following Milestone 4 completion commands passed after the pipeline rewrite:

```bash
make -C soc lint
make -C soc test-core-wait
make -C soc test-core
make -C soc test-retire-trace
make -C soc test-spike-lockstep
make -C soc test-csr
make -C soc test-m
make -C soc test-c
make -C soc test-spike-lockstep-mc
make -C soc test-sw-axi
make -C soc test-arch-generated
make -C soc regress
```
