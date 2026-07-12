# WB-Overlap Plan: 1-cycle local load/store

Status: planned (2026-07-12). Owner: PM = Claude, implementation = Codex.

## Background / measured problem

Microbenchmark on the AXI SoC sim (code in ITCM, data in DTCM, both 1-cycle
`m32_tcm`) shows every load and store costs 2 cycles even though the TCM
responds in 1 cycle:

| block (16 ops) | cycles/op today | target |
|---|---|---|
| independent `addi` | 1 | 1 (unchanged) |
| independent `lw` | 2 | **1** |
| independent `sw` | 2 | **1** |
| `lw` + dependent `addi` pair | 3 | **≤ 2** |

Root cause: the ID-EX stage holds the load/store with
`commit_stall = !commit_mem_done` until `dmem_resp_valid`, and
`commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid`
can never be true in the request cycle because `m32_tcm.resp_valid` is
registered (asserted the cycle after `fire`). Every local memory op therefore
burns one bubble in EX. On CoreMark (TCM-resident) this is ~0.22 CPI:
447,965 cycles/iter, CPI 1.532, 2.232 CoreMark/MHz with the current
`-O3 -fno-inline-functions` build.

## Goal

Let a LOCAL (`dmem_is_local=1`) load/store leave ID-EX in the cycle its
`dmem` request fires, complete in the WB stage when the (guaranteed
next-cycle) response arrives, and let the next instruction execute in ID-EX
in parallel.

## Scope — Phase 1 only

- Overlap applies ONLY when `dmem_is_local=1` (ITCM/DTCM/debug-mem window;
  `m32_tcm` ties `resp_err=0` and always responds exactly 1 cycle after
  accept). This means WB never raises a memory trap for an overlapped op.
- Non-local (AXI) loads/stores keep today's stall-in-EX behavior unchanged.
- At most ONE outstanding data memory op (the one in WB).
- Out of scope: AXI-side overlap, precise WB memory traps, store buffers,
  multiple outstanding ops. These are Phase 2 if ever.

## Required behavior

1. EX issues the local mem op request; on `dmem_request_fire` the op moves
   into WB carrying: pc, raw instr, rd, load/store kind, funct3 (size/sign),
   `addr[1:0]` lane bits, store data/addr metadata for the retire port.
   Load byte/halfword extraction and sign-extension move from EX to WB (or
   are computed from carried control bits when the response arrives).
2. The next instruction may enter and execute in ID-EX while the WB mem op
   waits for its response, but it may not commit/retire ahead of it
   (in-order retire preserved; the Spike lockstep retire stream must stay
   in program order with unchanged metadata semantics).
3. Load-use interlock: if the instruction in EX reads the WB load's rd,
   either forward `dmem_rdata` (registered TCM output, available at the
   start of the response cycle) into the EX operand muxes, or stall EX one
   cycle. Forwarding is preferred (pair = 2 cycles); a stall-based fallback
   (pair = 3 cycles) needs an explicit justification (e.g. FPGA timing).
   Store-address/store-data dependencies on an in-flight load follow the
   same rule. x0 writes never forward.
4. Back-to-back local mem ops: the op in EX may fire its request in the
   same cycle the WB op's response is accepted (TCM supports this), giving
   1 op/cycle sustained throughput.
5. A second mem op must NOT fire while the WB op's response is still
   outstanding (one-outstanding rule).
6. Misaligned load/store detection stays in EX before any request is issued
   (unchanged trap causes 4/6, faulting PC rule in the expected-trap tests
   stays valid).
7. Interrupts/traps raised by the instruction in EX must not corrupt the WB
   mem op: the WB op always completes and retires; the EX instruction takes
   the interrupt/trap afterwards as today (mepc points at the EX
   instruction).
8. `FENCE.I`, WFI-like idle, debug halt, and single-step must wait for the
   outstanding WB mem op to complete (`debug_halt_idle` already checks
   `dmem_pending_q`; keep that invariant with whatever new state is added).
9. CSR reads of `mcycle`/`minstret` from EX while a mem op is in WB must
   still see monotonically consistent values (retire counting happens at WB
   commit, unchanged).

## Acceptance criteria (all must pass)

1. `make -C soc lint` clean.
2. `make -C soc regress` passes (Icarus + Verilator where applicable),
   including: `test-core`, `test-core-wait`, `test-csr`, `test-m`,
   `test-c`, `test-compliance`, `test-retire-trace`,
   `test-spike-lockstep`, `test-spike-lockstep-mc`,
   `test-spike-lockstep-csr`, `test-axi`, `test-sw`, `test-sw-axi`,
   `test-arch-generated`.
3. New focused unit test (assembly + testbench check or an extension of
   `core_pipeline_hazards.S` / `test-core-wait`) covering, on the local
   path: back-to-back lw/lw, sw/sw, lw/sw, sw/lw; load-use with 0 and 1
   intervening instruction; store-data and store-address dependence on an
   in-flight load; taken branch immediately after an overlapped mem op
   (wrong-path instruction must not fire a dmem request or retire); local
   mem op immediately followed by a non-local (AXI) mem op and vice versa.
4. Cycle counts on the LSU microbenchmark (16-op blocks, ITCM code, DTCM
   data): lw = 1 cycle/op, sw = 1 cycle/op, load-use pair ≤ 2 cycles.
5. CoreMark TCM-resident sim (1 iteration, built with `-O2`, ITERATIONS=1,
   COREMARK_SIM_SMOKE): "Correct operation validated" AND Total ticks ≤
   410,000. Baseline for comparison (same -O2 build, before this change):
   456,960 cycles, CPI 1.577, 2.188 CoreMark/MHz. Expected after ≈ 392k
   cycles ≈ 2.55 CoreMark/MHz. Report the exact number. (Build it by
   overriding SDK_CFLAGS on the make command line with -O2; do not edit
   the coremark Makefile.)
6. Direct/AXI uart_hello smokes still within their Makefile cycle guards
   (`SOC_DIRECT_FW_MAX_CYCLES`, `SOC_AXI_FW_MAX_CYCLES`); if the counts
   improve, update the recorded numbers in AGENT.md/docs rather than
   loosening guards.
7. `soc/docs/core_pipeline_contract.md` updated: data-interface and stall
   rules describe the WB-overlap contract (one outstanding local op, WB
   completion, forwarding/interlock rule, in-order retire).
8. AGENT.md "目前狀態" updated to reflect the new pipeline behavior.

## Constraints

- Verilog only (no SystemVerilog-only syntax), `default_nettype none`
  discipline, sync reset style per AGENT.md.
- Do NOT modify `sw/sdk/app/coremark/Makefile` (it has an intentional
  pending change) and do not commit anything; leave all changes uncommitted
  in the working tree for PM review.
- Do not change bus-facing interfaces of `m32_tcm`, the AXI adapters, or
  SoC tops unless strictly required; the change should be contained in
  `m32_core.v` plus tests/docs.
- Keep the retire observation port field semantics unchanged (Spike
  lockstep depends on them).
