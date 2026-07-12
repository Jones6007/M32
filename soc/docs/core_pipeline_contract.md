# Core Pipeline Contract

This document records the control contracts that the current 3-stage core must
preserve. The original single-cycle RV32I baseline has been replaced by an
IF / ID-EX / WB-commit pipeline, while the interfaces and regression tests
remain the guardrails for future refactors.

## Scope

- Pipeline direction: single-issue 3-stage core.
- Current ISA scope: RV32I plus RV32M, RV32C/Zca, Zicsr baseline, and Zifencei
  no-op behavior.
- Out of scope for this contract slice: compressed extensions beyond Zca, full
  privileged architecture signoff, external interrupt completion, and Spike
  lockstep fields beyond the retire observation port described below.

## Proposed Stages

- IF: drives instruction request address and accepts instruction response.
- ID/EX: decodes the instruction, reads registers, resolves ALU, branch, jump,
  load/store address, and trap decisions.
- WB: commits integer register writes and final load data.

The exact register boundaries may change, but externally visible behavior must
match the contracts below.

## Instruction Interface

- `imem_valid` must remain asserted until `imem_ready` accepts a request.
- `imem_resp_valid` may arrive after non-zero latency.
- Once an instruction response has been accepted, the core must either execute
  it exactly once or discard it because of a higher-priority flush/redirect.
- During a D-side load/store wait, the core must not repeatedly consume the same
  instruction response. The current pipeline deasserts `imem_resp_ready` while
  holding the accepted instruction.
- `test-core-wait` covers this by delaying a load response and requiring
  `imem_resp_ready` to deassert during the wait.

## Data Interface

- `dmem_valid` must remain asserted until `dmem_ready` accepts a request.
- A non-DTCM load/store remains in ID-EX until its data response is accepted.
  This includes D-side accesses to ITCM and debug memory as well as AXI.
- An aligned DTCM load/store (`dmem_is_dtcm=1`) may leave ID-EX when its request
  fires. It occupies WB as the sole outstanding data operation and completes
  there on the guaranteed next-cycle, error-free DTCM response.
- `dmem_local_rdata` is the DTCM's registered raw response word and the
  WB-overlap forwarding source. Saved lane and `funct3` controls format it at
  forwarding/writeback consumers. `dmem_rdata` remains the normal response bus
  for ITCM, debug-memory, and non-local loads completing in ID-EX.
- WB may accept a new DTCM operation in the same cycle that the prior DTCM
  response is accepted. No second request may fire while that response
  is outstanding.
- The core must keep enough instruction context across a data wait to retire the
  original load/store exactly once.
- Misaligned halfword/word load/store traps are raised before issuing a D-side
  request.
- `test-core-wait`, `test-core`, `test-compliance`, `test-sw`, and
  `test-sw-axi` cover D-side wait behavior at different integration levels.

## Stall Rules

- A stage that waits for instruction or a non-DTCM data response must hold its
  instruction context and prevent younger instructions from committing.
- A younger instruction may execute in ID-EX beside a WB-DTCM operation, but
  WB is the in-order retirement boundary and the younger instruction cannot
  replace or retire ahead of it.
- The raw DTCM word and load controls registered in WB are formatted and
  forwarded to all EX operand paths,
  including load-use, store-address, and store-data dependencies. `x0` never
  forwards.
- Fence/idle/debug halt and single-step drain the outstanding WB-DTCM operation
  before becoming idle or changing debug state.
- Store address and store data dependencies must use the architecturally latest
  register values.
- `core_pipeline_hazards.S` covers back-to-back ALU dependencies, load-use, and
  store address/data dependencies.

## Redirect And Flush Rules

- Taken branch, `JAL`, and `JALR` resolve their next PC (`commit_next_pc`) in
  ID-EX. Fetch is redirected to that PC on a **misprediction** — that is, when
  the resolved `commit_next_pc` differs from the PC the fetch stage actually
  went to (`predicted_next_pc`). With branch prediction disabled/absent this is
  identical to "redirect on every taken transfer".
- Younger wrong-path instructions must not commit register writes, memory
  writes, or pass/fail magic writes. Speculation is exactly one instruction
  deep: a control transfer resolves in ID-EX while the only younger instruction
  is still in IF/prefetch, so a wrong-path instruction is squashed by the
  redirect before it can commit. No wrong-path architectural state is produced.
- Redirect target alignment is checked with IALIGN=32 in the current baseline.
- `JALR` clears bit 0 before the alignment check.
- `test-core-wait` covers a taken branch immediately after a delayed load-use
  chain and verifies the skipped store does not execute.
- `core_pipeline_hazards.S` covers taken branch, `JAL`, and `JALR` flush
  behavior in the normal core regression.

### Branch prediction (BTB + 2-bit BHT)

- The fetch stage carries an optional prediction (`idex_pred_taken_q`,
  `idex_pred_target_q`) alongside each instruction. A direct-mapped table
  (`BTB_INDEX_BITS`-indexed by the instruction's own PC) holds `{valid, tag,
  target, 2-bit saturating counter}`; a hit with `counter[1]` set predicts
  taken and steers the next fetch PC to the cached target.
- The predictor is purely microarchitectural: it changes only *when* fetch is
  redirected, never the architecturally committed state. Spike lockstep must
  remain bit-identical with the predictor on or off; only cycle counts change.
- Only direct PC-relative transfers are learned (`BRANCH`, `JAL`, `C.J/C.JAL`,
  `C.BEQZ/C.BNEZ`). Indirect transfers (`JALR`, `C.JR/C.JALR`, `cm.popret`,
  `cm.jt`) are left unallocated and mispredict-redirect as before.
- The predictor must index by the instruction's real PC. For a 32-bit
  instruction that crosses a word boundary the real PC is `if_rvc_cross_pc_q`
  (the low half), not `fetch_resp_pc` (which points at the high-half word on the
  completion cycle); the fetch-side index and the ID-EX-side training index must
  agree, or cross-word branches silently go unpredicted.

## Trap Priority

- Current trap support is limited to illegal instruction, instruction address
  misalignment, load/store address misalignment, instruction/data access fault,
  `ECALL`, and `EBREAK` indication.
- Trap must prevent younger instructions from committing.
- Trap PC and raw instruction must identify the faulting instruction.
- CSR trap entry/return behavior is implemented for the Milestone 5
  Machine-mode scope.

## Commit Contract

`m32_core` exposes an observation-only retire interface that is used as the
Spike lockstep boundary for the current local-core regression scope.

The retire event must be emitted only for instructions that architecturally
commit or for the single faulting instruction that raises a trap. A flushed or
stalled instruction must not generate a normal retire event.

Current retire metadata:

- `retire_valid`
- `retire_pc`
- `retire_instr`
- `retire_wb_en`, `retire_wb_rd`, `retire_wb_data`
- `retire_mem_valid`, `retire_mem_we`, `retire_mem_addr`,
  `retire_mem_wdata`, `retire_mem_wstrb`
- `retire_trap`, `retire_trap_cause`

Future lockstep metadata still needs instruction length and interrupt state once
RV32C and CSR/interrupt support are added.

`test-core-wait` validates the first observable contract by checking that a
delayed load retires exactly once with the expected writeback and memory
metadata, and that the wrong-path store after a taken branch does not retire.
`test-retire-trace` records normal and trap smoke retire streams from both
Icarus and Verilator, parses each record with
`soc/scripts/compare_retire_traces.py`, and requires the traces to match. This
provides a stable input format for the later Spike/Sail comparison harness.
`test-spike-retire-prefix` is the first Spike-backed smoke: it links
`core_alu_imm` at target text base `0x80000000`, runs only the prefix before the
target magic store, and compares retired PC/instruction records with the M32
trace.

## Required Tests

- `make -C soc test-core-wait`
- `make -C soc test-retire-trace`
- `make -C soc test-spike-retire-prefix`
- `make -C soc test-core`
- `make -C soc test-compliance`
- `make -C soc test-sw-axi`
- `make -C soc regress`

Before a pipeline refactor is merged, these tests must pass with both Icarus and
Verilator where the make target requires both.
