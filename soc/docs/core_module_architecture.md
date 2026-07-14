# Core Module Architecture

This document describes how the M32 core (`soc/rtl/core/`) is decomposed into
one-module-per-file submodules and how they fit together. It is meant as the map
from the RTL to a teaching narrative: each submodule is a self-contained concept
that a reader can study in isolation, while `m32_core.v` is the pipeline/control
spine that wires them into a working single-issue, in-order RV32IMC_Zc core.

The decomposition is behavior-preserving: the split was made under the full
regression suite (`make regress`, iverilog **and** verilator), which stays at the
pre-split baseline (439 PASS). The functional units and pipeline stages below
correspond directly to the [Core Pipeline Contract](core_pipeline_contract.md).

## Pipeline at a glance

The core is a single-issue, in-order pipeline with three architectural points:

```
        +-------------------- redirect / flush --------------------+
        |                                                          |
   IF (m32_fetch) --packet--> ID/EX (m32_core decode + execute) --> WB (commit)
        |                        |        |        |        |
     m32_branch_predict     m32_decoder m32_regfile m32_alu  m32_csr
     (predict/redirect)      (fields+   (operands)  m32_lsu  (read/write)
                              immediates)           m32_divider
```

- **IF** issues the instruction request and reassembles compressed / boundary-
  crossing instructions, then presents a *fetch packet* to ID.
- **ID/EX** decodes, reads operands, runs the functional units, resolves
  branches/jumps/traps, and drives the single outstanding data-memory access.
- **WB** commits the register result (with write-forwarding back into ID/EX) and
  the CSR / retire side effects.

Only one instruction is live in ID/EX at a time; multi-cycle work (loads/stores,
divide, and the Zcmp/Zcmt macro-ops) stalls ID/EX until it completes.

## Submodules

Each file begins with a doc-comment header; this table is the index.

| Module | File | Role |
| --- | --- | --- |
| `m32_fetch` | `m32_fetch.v` | Fetch PC, request/response tracking, RVC realignment, redirect priority. |
| `m32_branch_predict` | `m32_branch_predict.v` | Direct-mapped BTB + 2-bit saturating BHT; speculative fetch redirect. |
| `m32_decoder` | `m32_decoder.v` | Instruction field extraction and every RV32I/C immediate format. |
| `m32_regfile` | `m32_regfile.v` | 32×32 general-purpose registers, one write port, x0 hardwired to zero. |
| `m32_alu` | `m32_alu.v` | Single-cycle integer ALU (arith/logic/shift) plus the four RV32M multiplies. |
| `m32_divider` | `m32_divider.v` | Multi-cycle radix-4 divide/remainder unit. |
| `m32_lsu` | `m32_lsu.v` | Load extract/extend, store byte-lane steering, and alignment checking. |
| `m32_csr` | `m32_csr.v` | Machine / debug / trigger CSR file with write-forwarding and trap events. |
| `m32_core` | `m32_core.v` | Decode/execute control, hazard/stall, commit, trap/debug, Zcmp/Zcmt FSM. |

### m32_fetch — the front end

Owns `if_pc_q`, the single outstanding-request tracker, and the RVC
boundary-crossing reassembly state. It drives the instruction-memory port and
presents a *fetch packet* — `{instr_pc, instr_word, instr_half, compressed, err,
step, valid}` — that the core's ID stage latches into the ID/EX registers.

PC redirection has a fixed priority, matching the pipeline flush order:

```
reset > trap-freeze > debug/trap flush > EX redirect/trap > predicted/sequential
```

Branch prediction lives outside the fetch unit (it needs the BTB), so the fetch
unit takes `pred_taken`/`pred_target` as inputs and applies them to the next PC.

### m32_branch_predict — speculative redirect

A tagged, direct-mapped Branch Target Buffer with a 2-bit saturating counter per
entry (the classic Smith predictor). A tag hit with the counter MSB set predicts
"taken", letting IF redirect on the same cycle the branch is fetched. The entry
is allocated/updated when the branch resolves in EX; only valid bits reset.

### m32_decoder — instruction formats

Pure combinational: it slices out the register specifiers and reconstructs every
immediate the ISA scatters across the instruction word — the base I/S/B/U/J
formats and the compressed CI/CIW/CL/CS/CB/CJ forms plus the Zcb and stack
offsets. It exports the `opcode`/`funct` fields but **not** the opcode-level
control decode, which is fused with execute in the spine (see below).

### m32_regfile — architectural state

The 32 GPRs with one synchronous write port and x0 forced to zero. Because this
core evaluates a 32-bit instruction's operands *and* every compressed operand
candidate in parallel before the opcode selects, the file exposes several named
read ports rather than a fixed 2R1W port set; the spine layers WB
write-forwarding on top of these raw reads.

### m32_alu / m32_divider — arithmetic

`m32_alu` is a pure function `(op, a, b) -> y` covering the single-cycle integer
results and the four multiplies. `m32_divider` is the multi-cycle exception: a
radix-4 (2 bits/cycle) long division with a start/busy/result handshake that
stalls EX until the quotient or remainder is ready.

### m32_lsu — the data-memory datapath

Combinational byte-lane work for memory accesses: extract and sign/zero-extend a
loaded sub-word, replicate store data into the right lanes with a write strobe,
and flag half/word misalignment. The multi-cycle request/response handshake,
stall, and access-fault handling stay in the spine. It is instantiated twice —
once for the live EX access and once for the WB overlap-forwarded local load.

### m32_csr — control and status

Holds the M-mode, debug (0.13.2), and trigger CSRs. It integrates
write-forwarding "views" (so a CSR read sees a write still in WB), a
combinational read port, and the trap / `mret` / debug-entry write events, all
applied with the same priority the pipeline uses for its flush.

## What stays in the spine (`m32_core.v`)

The spine keeps everything that is genuinely *fused* across decode and execute,
plus the pipeline mechanics:

- **Opcode-level control decode + execute.** Each opcode both decodes and
  computes its result in one combinational block, muxing the functional-unit
  outputs into the commit signals. Separating a pure single-µop decoder from
  execute would be a full datapath rewrite and is intentionally out of scope.
- **Hazard / stall / write-forwarding.** Operand bypass from WB, load-use
  interlocks, and the single-outstanding data-memory sequencing.
- **Zcmp push/pop and Zcmt.** These are multi-cycle *macro-ops* driven by a small
  state machine; they do not fit a single-µop model and are sequenced here.
- **Trap / interrupt / debug entry.** The `pipeline_flush` arbitration (six named
  debug/trap-entry conditions) and the redirect targets fed to fetch and CSR.

## Suggested chapter mapping (for the book)

| Chapter theme | Primary module(s) |
| --- | --- |
| Instruction fetch and the C extension | `m32_fetch` |
| Branch prediction | `m32_branch_predict` |
| Instruction formats and immediates | `m32_decoder` |
| The register file and operand forwarding | `m32_regfile` + spine bypass |
| Integer arithmetic | `m32_alu` |
| Multi-cycle division | `m32_divider` |
| Loads, stores, and alignment | `m32_lsu` |
| Privileged state, traps, and debug | `m32_csr` + spine trap control |
| Putting it together: the pipeline | `m32_core` |

## Build wiring

All core submodules are listed once in the `M32_CORE_SRCS` variable in
`soc/Makefile` (used by every testbench build) and in `soc/rtl/files.f` (used by
`make lint` and synthesis). Adding or renaming a submodule means editing only
those two lists.
