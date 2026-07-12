# M32 Implementation Roadmap

## Milestone 0: Project Skeleton

Status: complete.

- Create repository directory layout.
- Add SoC Makefile entry points.
- Add tool version checks.
- Add empty RTL filelist.
- Keep lint/regression callable before RTL exists.

Exit criteria:

- `make -C soc check-tools` runs and reports available tools.
- `make -C soc lint` succeeds or clearly skips because no RTL exists.
- `make -C soc regress` succeeds with Milestone 0 placeholders.

## Milestone 1: Minimal RV32I Core

Status: complete for the current baseline. A single-cycle RV32I core, local-memory regression
testbench, and local compliance-style RV32I suite exist. This is not the final
pipeline architecture.

- Implement a simple RV32I core with local instruction/data memory.
- Start without RV32M, RV32C, CSR, interrupt, or AXI.
- Define simulation pass/fail convention.
- Add assembly or C smoke tests.
- Add a local compliance-style RV32I test entry point before official
  `riscv-arch-test` integration.

Exit criteria:

- Core runs small programs from local memory. Done for current regression.
- Arithmetic, signed/unsigned branch edges, not-taken misaligned branch behavior, jump/link edges, IALIGN=32 JAL/JALR/branch alignment, load/store byte lanes, x0, AUIPC, JALR bit masking, FENCE/FENCE.I, and mcause-style trap cause checks pass. Done for current regression.
- `make -C soc test-core` runs both Icarus and Verilator. Done.
- `make -C soc test-compliance` runs local RV32I compliance-style tests with
  both Icarus and Verilator. Done.
- Official `riscv-arch-test` is available as a submodule under
  `soc/third_party/riscv-arch-test`.

## Milestone 2: RV32I Regression Baseline

Status: complete for RV32I simulation. Spike lockstep exists for the local
RV32I, RV32M, and current RV32C/Zca tests as part of Milestone 7.

- Expand instruction tests.
- Cover immediate decode, branch/jump targets, load/store sizes, and x0 behavior.
- Add focused tests for known RISC-V decode hazards.
- Connect the pinned `soc/third_party/riscv-arch-test` submodule to the local
  build/simulation flow.

Exit criteria:

- RV32I subset regression is stable.
- Failing tests are reproducible through make targets.
- Official ACT4-generated RV32I tests run through both Icarus and Verilator.

## Milestone 3: AXI4-Lite ROM/BRAM/UART

Status: complete for the current ROM/BRAM/UART/CLINT/TCM simulation scope.
A first SoC-level simulation wrapper, UART smoke firmware
path, AXI4-Lite UART wrapper, AXI4-Lite BRAM wrapper, AXI4-Lite read-only ROM
wrapper, 2-slave BRAM/UART AXI interconnect, 3-slave ROM/BRAM/UART AXI
interconnect, standalone D-side LSU AXI adapter smoke tests, standalone
instruction-side AXI read adapter smoke tests, standalone instruction prefetch
buffer smoke tests, standalone core-local TCM smoke tests, standalone 2-master
ROM read arbiter smoke tests, and an AXI-backed D-side SoC UART firmware smoke
exist. The
BRAM/ROM/interconnect read and write paths accept a new transaction in the same
cycle that the previous response is accepted where applicable; the LSU adapter
accepts the next load/store request in the same cycle as the previous response.
The core D-side now has request/response handshake support. The AXI-backed SoC
wrapper uses the target reset vector, 16 KiB ITCM/DTCM local decode, a front
CLINT/rest decode, and downstream ROM/BRAM/UART decode: CLINT at
`0x0200_0000`, Boot ROM at `0x8000_0000`, ITCM at `0x8001_0000`, DTCM at
`0x8002_0000`, BRAM at `0x8004_0000`, and UART at `0x1000_0000`.
Instruction fetches go through `m32_ifetch_prefetch_buffer`; ITCM hits use the
local TCM path, and non-ITCM fetches use `m32_ifetch_axi_adapter` plus the
shared AXI ROM/BRAM read path. The core instruction interface now exposes
valid/ready/response handshake ports and holds an accepted instruction response
across D-side load/store wait states; the direct SoC wrapper also uses
`m32_tcm` for ITCM/DTCM and routes IF through `m32_ifetch_prefetch_buffer`
before ITCM. The prefetch buffer bypasses same-cycle memory responses and
issues the next sequential request in the same cycle, so synchronous ITCM has a
one-cycle initial fill latency but steady-state one-instruction-per-cycle
delivery for straight-line code. Current direct `uart_hello` firmware smoke is
24 cycles and is guarded by `SOC_DIRECT_FW_MAX_CYCLES=25`; current AXI firmware
smoke is about 71 cycles through the AXI-backed path and is guarded by
`SOC_AXI_FW_MAX_CYCLES=80`.
Standalone instruction fetch buffer handshake tests now cover back-to-back
request acceptance, response stalls, and flush behavior.
Standalone instruction prefetch buffer tests now cover 2-entry prefetch fill,
FIFO hit, same-PC replay, redirect discard, and flush behavior.
Standalone instruction fetch AXI adapter tests now cover back-to-back
response/request handoff, AR stall, R stall, and AXI error propagation.
Standalone 2-master read arbiter tests now cover back-to-back response/request
handoff, per-master response skid buffering, AR stall, and alternating grants
under contention.

- Add AXI4-Lite master path. D-side path is connected in `m32_soc_axi_top`;
  instruction-side read adapter is connected in `m32_soc_axi_top` through a
  ROM read arbiter.
- Add Boot ROM and BRAM. BRAM AXI wrapper, read-only ROM AXI wrapper, and
  ROM/BRAM/UART decode exist; the AXI-backed SoC top uses target Boot ROM
  `0x8000_0000`, 16 KiB ITCM `0x8001_0000`, 16 KiB DTCM `0x8002_0000`, and
  BRAM `0x8004_0000` decode. Non-ITCM instruction fetch uses
  `m32_ifetch_prefetch_buffer`, `m32_ifetch_axi_adapter`, and the shared
  ROM/BRAM AXI read path.
- Add ITCM/DTCM. Done for both the direct and AXI-backed SoC paths with
  `m32_tcm`; standalone `test-tcm` covers byte strobes, one-cycle response
  behavior, and response backpressure. Direct and AXI-backed SoC instruction
  fetches both go through `m32_ifetch_prefetch_buffer`.
- Add instruction fetch handshake/buffer path. Core IF handshake ports exist,
  core instruction hold across D-side wait states is covered by
  `test-core-wait`;
  standalone `m32_ifetch_buffer` is covered by `test-ifetch`, and
  `m32_ifetch_prefetch_buffer` is covered by `test-ifetch-prefetch` plus wired
  into the direct SoC path before ITCM and into the AXI-backed SoC top before
  ITCM/AXI fetch routing. The AXI-backed top limits speculative prefetch fill
  to one entry to reduce shared BRAM read-port contention. Core testbench paths
  keep the local-memory tie-off for focused core regression.
- Add UART smoke path.
- Move firmware execution toward SoC-level memory map. AXI-backed firmware smoke,
  direct local-memory smoke, local core regression, and local compliance-style
  tests now use target reset `0x8000_0000` plus BRAM pass magic at
  `0x8004_0ff0`.

Exit criteria:

- Firmware can print through UART in simulation. Done for both the direct MMIO
  SoC wrapper and the AXI-backed D-side SoC wrapper.
- AXI tests cover split AW/W, ready stalls, and back-to-back transactions. Done
  for the standalone UART AXI4-Lite wrapper.
- AXI subsystem tests cover BRAM byte strobes, UART decode, and unmapped
  `DECERR`. Done for the standalone 2-slave interconnect.
- AXI subsystem tests cover ROM/BRAM/UART decode, ROM write `SLVERR`, and
  unmapped `DECERR`. Done for the standalone 3-slave interconnect.
- BRAM/interconnect read path supports back-to-back reads when `RREADY` remains
  asserted. Done and covered by `test-axi`.
- ROM read path supports back-to-back reads when `RREADY` remains asserted and
  write attempts return `SLVERR`. Done and covered by `test-axi`.
- BRAM/interconnect write path supports back-to-back writes when `BREADY`
  remains asserted. Done and covered by `test-axi`.
- D-side LSU AXI adapter captures each request before launching AXI, which cuts
  the core address-generation path from the AXI fabric for FPGA timing. It
  supports sequential load/store traffic and is covered by `test-axi`.
- Instruction-side AXI read adapter supports back-to-back fetch request
  acceptance when the previous read response is accepted, and handles AR/R
  stalls plus read error propagation. Done as a standalone module and covered by
  `test-ifetch-axi`.
- I-side and D-side shared read arbitration supports back-to-back handoff,
  per-master response skid buffering, AR stalls, and alternating grants under
  contention. Done as a standalone module and covered by `test-axi`.
- Core D-side can wait for non-zero-latency load/store responses. Done and
  covered by `test-core`, `test-compliance`, `test-sw`, and `test-sw-axi`.
- Core instruction response hold across D-side load/store wait states is done;
  wait-state load-use plus taken branch flush is covered by `test-core-wait`.
- Standalone instruction fetch buffer supports back-to-back request acceptance,
  response stalls, and flush. Done and covered by `test-ifetch`.
- Instruction prefetch buffer supports 2-entry sequential prefetch, FIFO hits,
  same-PC replay, response bypass, same-cycle next sequential request issue,
  redirect discard, and flush. Done as a standalone module and wired into the
  direct and AXI-backed SoC tops; the AXI top currently sets an effective
  speculative limit of one entry. Covered by `test-ifetch-prefetch`, `test-sw`,
  and `test-sw-axi`.
- Core-local TCM RTL exists and is covered by `test-tcm`; direct and
  AXI-backed SoC wrappers both expose 16 KiB ITCM/DTCM paths. Direct
  `uart_hello` completes in 24 cycles, with `SOC_DIRECT_FW_MAX_CYCLES=25`
  guarding against front-end regressions.
- AXI-backed SoC firmware fetch path uses the instruction prefetch buffer,
  Boot ROM reset fetch, optional 16 KiB ITCM fetch, and shared ROM/BRAM AXI
  read path for non-TCM addresses. CLINT is at `0x0200_0000`, DTCM at
  `0x8002_0000`, and BRAM data/pass magic under `0x8004_0000`. Done and
  covered by `test-sw-axi`; current UART firmware smoke is about 71 cycles, and
  `SOC_AXI_FW_MAX_CYCLES=80` guards against cycle-count regressions.

## Milestone 4: Pipeline and Hazards

Status: complete for RTL. `m32_core` is now a single-issue 3-stage IF /
ID-EX / WB-commit pipeline. WB/commit owns GPR writeback, CSR write commit,
trap/interrupt commit, and retire metadata emission. The hazard/flush
regression baseline exists as `sw/tests/core_pipeline_hazards.S` and is
automatically included in `make -C soc test-core`. `test-core-wait` also covers
D-side wait-state instruction hold, load-use after a delayed load response, and
taken branch flush. The pipeline/hazard control contract is documented in
`soc/docs/core_pipeline_contract.md`. `m32_core` exposes an observation-only
retire interface for PC, instruction, GPR writeback, memory, and trap metadata;
`test-core-wait` checks delayed-load retire metadata and wrong-path store
suppression.

The concrete implementation slices are tracked in `soc/docs/m4_pipeline_plan.md`.

- Convert the core toward the target 3-stage single-issue pipeline. Done.
- Define stall, flush, redirect, and commit contracts. Done in
  `soc/docs/core_pipeline_contract.md`.
- Add initial retire observation metadata for future lockstep. Done in
  `m32_core` and covered by `test-core-wait`.
- Add a simulator-independent retire trace artifact. Done with
  `test-retire-trace`.
- Add a Spike-backed local RV32I lockstep comparison. Done with
  `test-spike-lockstep`; RV32M/current RV32C/Zca coverage is done with
  `test-spike-lockstep-mc`.
- Add hazard tests for dependencies and control flow. Done with
  back-to-back ALU dependencies, load-use, store address/data dependencies, and
  taken branch/JAL/JALR flush coverage.
- Re-enable RV32M/RV32C through the pipeline. Done; RV32M divide/remainder uses
  a multicycle radix-4 divider.

Exit criteria:

- Pipeline tests pass on a real 3-stage RTL implementation. Done via
  `make -C soc regress`.
- Branch flush and load-use behavior are documented and verified. Done via
  `core_pipeline_hazards.S`.
- Pipeline control contract is documented. Done via
  `soc/docs/core_pipeline_contract.md`.
- Initial retire observation interface exists and is covered for the delayed
  load / wrong-path store case. Done.
- Icarus and Verilator can emit matching retire traces for `core_smoke`. Done.
- A Spike-backed comparison exists for local RV32I core tests and diagnoses PC,
  instruction, integer writeback, memory metadata, store data, and trap cause
  mismatches. Done.

## Milestone 5: CSR, Trap, and Timer

Status: done for the current Machine-mode scope. `m32_core` implements the
Machine-mode CSR set used by the local and generated tests, trap entry to
`mtvec`, `MRET`, `ECALL` handling, Zicsr read/write/set/clear semantics, and
machine timer/software interrupt inputs gated by `mstatus.MIE` plus
`mie.MTIE`/`mie.MSIE`. The read-only `mhartid` CSR (0xf14, returns 0) and `wfi`
(decoded as a NOP) are implemented so bare-metal/FreeRTOS code no longer traps on
them. `test-csr` covers CSR read/write, Zicsr semantics, trap
entry/return, and a timer interrupt smoke with both Icarus and Verilator.
`test-spike-lockstep-csr` compares a Spike-compatible Zicsr semantics smoke.
`m32_clint_axi` provides AXI4-Lite `msip`, `mtimecmp`, and `mtime` registers,
and `m32_soc_axi_top` connects CLINT MSIP/MTIP to the core interrupt inputs.
`sw/firmware/clint_interrupts.S` covers CLINT-backed software and timer
interrupt firmware smoke through `test-sw-axi`.

- Add Machine-mode CSR baseline. Done for the current core-level baseline.
- Add exceptions, `ECALL`, `EBREAK`, and `MRET`. Done for the current
  core-level baseline.
- Add Zicsr instruction semantics coverage. Done with local CSR tests and a
  Spike-compatible CSR lockstep smoke.
- Add machine timer interrupt path. Done as a core-level `timer_irq` input;
  AXI SoC top now drives it from CLINT MTIP.
- Add machine software interrupt path. Done as a core-level `software_irq`
  input; AXI SoC top now drives it from CLINT MSIP.
- Add `mhartid` and `wfi`. Done: `mhartid` is a read-only 0 CSR and `wfi`
  retires as a NOP, covered by `core_csr_mhartid_wfi` in `test-csr`. This lets
  the FreeRTOS SDK use the stock RISC-V port (which reads `mhartid`) and `wfi`
  in its idle/halt paths.

Exit criteria:

- Trap entry/return tests pass. Done for the current 3-stage core via
  `test-csr` and `make -C soc regress`.
- Zicsr semantics tests pass. Done through `test-csr` and
  `test-spike-lockstep-csr`.
- Timer interrupt firmware smoke test passes. Done through CLINT-backed
  `clint_interrupts` in `test-sw-axi`.
- Software interrupt firmware smoke test passes. Done through CLINT-backed
  `clint_interrupts` in `test-sw-axi`.

## Milestone 6: RV32M and RV32C

Status: done for the current RV32IM_Zicsr_Zifencei_Zce scope. RV32M
multiply/divide behavior is implemented, covered by `test-m` with both Icarus
and Verilator, and compared against Spike by `test-spike-lockstep-mc`. RV32C is
available behind the `ENABLE_RVC` core parameter and now covers the full Zce
compressed set (Zca + Zcb + Zcmp + Zcmt) through local `test-c` smoke tests,
generated ACT4 Zca tests, and Spike lockstep. A 32-bit instruction crossing a
32-bit fetch word boundary is covered. `c.ebreak` trap behavior and compressed
reserved/hint behavior are covered for C.NOP/HINT pass cases and
ADDI4SPN/ADDI16SP/LUI/LWSP/JR reserved illegal traps.

Zcb adds the simple compressed ops (c.lbu/c.lhu/c.lh/c.sb/c.sh,
c.zext.b/c.sext.b/c.zext.h/c.sext.h, c.not, c.mul; c.zext.w is left illegal
since Zba is not implemented). Zcmp adds the stack push/pop
(cm.push/cm.pop/cm.popret/cm.popretz) and the register moves
(cm.mvsa01/cm.mva01s); the stack instructions run on a multi-cycle memory
sequencer that drives one word per cycle through the single D-side port and
follows the Zcmp ABI frame layout (ra at the lowest register slot, verified
against GCC `.cfi_offset` and Spike). Zcmt adds the table jumps (cm.jt/cm.jalt)
and the `jvt` CSR (0x017). Each multi-effect compressed instruction emits one
retire-observation record per architectural effect (same PC) and counts once in
`minstret`; `test-spike-lockstep-mc` compares every effect against Spike.

- Add multiply/divide behavior. Done.
- Add compressed instruction decode. Done for the full Zce set (Zca + Zcb +
  Zcmp + Zcmt).
- Add fetch FIFO behavior for mixed 16-bit and 32-bit instructions. Done for
  the current core fetch contract: compressed halfword stepping and cross-word
  32-bit instruction assembly are covered in the core; the standalone prefetch
  FIFO exposes a 32-bit word interface to the core.

Exit criteria:

- RV32IMC-focused tests pass. Done for the current RV32IM_Zicsr_Zifencei_Zce
  scope: `test-m`, `test-c`, `test-spike-lockstep-mc`, and generated ACT4
  I/M/Zicsr/Zifencei/Zca tests pass. The Zce additions are covered by
  `core_c_zcb`, `core_c_zcmp_mv`, `core_c_zcmp_pushpop` (including a full
  {ra,s0-s11} round-trip), and `core_c_zcmt`, all matching Spike.
- Cross-boundary compressed fetch cases are covered for compressed instructions
  in upper/lower halfwords and a 32-bit instruction that starts at halfword
  offset 2.

## Milestone 7: Spike Lockstep

Status: done for the current local-core scope. Local RV32I normal and
expected-trap tests, RV32M, current executable RV32C/Zca tests, compressed trap
tests, and a Spike-compatible Zicsr CSR semantics smoke are compared against
Spike. Broader privileged trap-handler signoff remains future work because the
current bare Spike flow stops at Machine ECALL instead of executing the local
handler path.

- Extend the existing retire observation interface into the stable lockstep
  boundary. Done for the current local-core scope.
- Compare retired instruction stream against Spike. Done for local RV32I
  `core_*.S` tests including expected traps, RV32M tests, current RV32C/Zca
  tests, compressed trap tests, and a Spike-compatible Zicsr CSR smoke.
- Start with RV32I and then enable M/C/CSR coverage. RV32I, executable M/C
  baseline coverage, compressed trap coverage, and a CSR semantics smoke are
  done; broader privileged trap-handler signoff remains a future item.

Exit criteria:

- Lockstep can diagnose PC, instruction, GPR writeback, memory, store data, and
  trap mismatches. Done for local RV32I core tests, expected traps, the current
  M/C/Zca tests, compressed trap tests, and the Spike-compatible CSR smoke.

## Milestone 8: PYNQ-Z2 Bring-Up

- Build PL-only BRAM/TCM configuration first. Initial PYNQ-Z2 wrapper, 50 MHz
  MMCM clock, XDC, UART TX serializer, AXI GPIO peripheral, and Vivado bitstream
  target are in place. The bitstream target initializes Boot ROM from
  `uart_hello.hex` by default. The current routed PYNQ-Z2 build with SPI flash
  XIP firmware meets 50 MHz timing with WNS `0.388 ns`, TNS `0.000 ns`, and
  WHS `0.039 ns`.
- Verify UART, timer, and GPIO on board. UART TX is verified on PYNQ-Z2:
  `uart_hello` emits `M32 SoC` on `/dev/ttyUSB0` at 115200 8N1. Timer IRQ is
  verified on board with `pynq_board_smoke`, which emits `PYNQ TIMER OK`; the
  same firmware drives an LED chase for GPIO output visual confirmation. UART
  RX is verified on board with `pynq_uart_echo`, sending `Z` on `/dev/ttyUSB0`
  and receiving `Z` back. SPI flash MMIO and the low 16 MiB read-only XIP
  window are integrated with register-selectable 1-bit, dual-output, and
  quad-output XIP read commands; `pynq_spi_flash_id` verifies a Digilent Pmod
  SF3 on PMODB by reading JEDEC ID `20 BA 19`, and
  `pynq_spi_flash_rw_xip` verifies erase/program, MMIO readback, and XIP
  readback in 1-bit, dual-output, and quad-output modes at flash offset
  `0x0010_0000`.
- Board debug access (RISC-V External Debug v0.13.2, EXECUTION-BASED). The JTAG
  DTM and RISC-V debug module are an opt-in feature behind the top-level
  `ENABLE_DEBUG` parameter (default `1'b0`). The debug model is execution-based:
  a `debug_req` makes the CPU take a debug exception, save PC to `dpc`, enter
  Debug Mode, and fetch a debug ROM at `0x800`; the hart runs the ROM's park
  loop and executes abstract-command / program-buffer sequences itself. The CPU
  only adds the debug CSRs (`dcsr`/`dpc`/`dscratch0/1`), trigger CSRs
  (`tselect`/`tdata1/2`/`tinfo`), a Debug-Mode bit and `dret`; everything else
  lives in the DM. The debug ROM and hart-visible registers (data0/1, program
  buffer, flags, whereto) sit in a 4 KiB debug region at `0x0-0x0FFF` reached
  over the core's DIRECT memory interface (decoded locally like ITCM/DTCM, not
  on AXI). System Bus Access is a separate AXI4-Lite master.
- CPI is preserved with debug enabled: instead of the earlier arbiter/D-side
  workaround, the core's zero-latency D-side response is gated to local
  memories (`dmem_resp_ready = dmem_pending_q || (dmem_request_fire &&
  dmem_is_local)`), which keeps TCM zero-latency and cannot form a
  combinational loop with the SBA arbiter. The representative all-TCM Dhrystone
  is cycle-for-cycle identical with and without debug: `cpi_x1000 = 2269`.
- The debug module supports single-hart halt/resume/single-step, Abstract
  Command Access Register (GPR + Machine CSR + `dcsr`/`dpc`/`dscratch`), a
  two-word Program Buffer, 8/16/32-bit System Bus Access over AXI-Lite, Abstract
  Access Memory (`cmdtype=2`, `datacount=2`) with `aampostincrement`, and two
  EXECUTE (PC/instruction-address) hardware triggers. Load/store watchpoint and
  data-value triggers are deferred (they read forwarded operands / the live
  D-side and are left out to avoid a combinational loop and any CPI cost).
  Covered in simulation by `test-core-debug`, `test-debug-dm`, and the JTAG/DMI
  SoC testbench `test-soc-debug` (both Icarus and Verilator; the SoC test drives
  the real core through the real debug ROM).
- The `ENABLE_DEBUG=1` PYNQ-Z2 bitstream closes timing (WNS `0.015 ns`,
  WHS `0.012 ns`, no LUTLP combinational loops). On board, OpenOCD over a
  Digilent JTAG-HS2 (`soc/scripts/openocd_hs2_m32_riscv.cfg`) reads IDCODE
  `0x04d32db3`, discovers `datacount=2`, `progbufsize=2`, `XLEN=32`,
  `misa=0x40001100`, and two triggers, and performs halt/resume/step (the hart
  running the debug ROM), Abstract Access Register GPR (`x5` round-trip) and CSR
  (`misa`) access, System Bus Access, and Abstract Access Memory read/write
  against BRAM (cross-checked with SBA). Build with
  `make -C soc fpga-pynq-z2-debug-bit`.
- 16550 UART + PLIC + external interrupt (MEIP). The console UART is a
  16550A-compatible core (`m32_uart16550`, word-strided reg-shift=2, 16-byte
  RX/TX FIFOs, IER/IIR/FCR/LCR/LSR/MSR/MCR/SCR, DLAB divisor driving the PHY
  baud). Its interrupt goes through a new RISC-V PLIC (`m32_plic_axi`,
  0x0c00_0000, 32 sources, single M-mode context, priority/enable/threshold/
  claim/complete) to the core's machine external interrupt (MEIP, mip bit 11,
  mcause 0x8000_000b), which the core now supports at priority external >
  software > timer. The AXI fabric was restructured into three branches off
  the master bus: a sysctrl branch sub-decoding CLINT (0x0200_0000) + PLIC
  (0x0c00_0000), a dedicated low-speed peripheral fabric (UART/GPIO/SPI at
  0x1000_0000), and a memory branch (XIP, ROM, BRAM via the ifetch+data read
  arbiters). All firmware moved to a shared `sw/include/uart16550.h` polled
  driver; `sw/firmware/uart_irq_echo.S` is an interrupt-driven RX echo
  (PLIC claim/complete in the MEIP handler). Covered in simulation by
  `test-core-irq`, `test-plic-axi`, `test-uart16550`, and the end-to-end
  `test-uart-isr` (UART irq -> PLIC claim source 1 -> MEIP -> handler -> echo).
  Non-debug CPI is unchanged (all-TCM Dhrystone cpi_x1000=2269). On the
  PYNQ-Z2 the bitstream meets timing (WNS 0.044 ns, no LUTLP loops); over the
  serial console at 115200, characters typed are echoed back by the RX
  interrupt handler, validating the whole 16550 -> PLIC -> MEIP chain on
  hardware.
- FreeRTOS + CRC flash boot. The FreeRTOS RISC-V port + BSP
  (uart16550/plic/clint) SDK under `sw/sdk` is simulation-verified
  (`bench-freertos-tick`, `bench-freertos-demo`, `test-crc-boot`); a CRC-32 v3
  flash header + CRC boot ROM verify the flash image before jumping to the
  entry. The `ENABLE_DEBUG=1` + CRC-boot-ROM bitstream
  (`fpga-freertos-demo-flash-debug-bit`) closes 50 MHz timing (WNS
  `0.160 ns`, WHS `0.033 ns`, 0 combinational loops). On PYNQ-Z2 the demo is
  verified end-to-end: booting the good flash image prints `BOOT: CRC OK` and
  runs the FreeRTOS multi-task demo (`[A] tick` heartbeat plus interrupt-driven
  `[B] rx=<c>` UART echo through PLIC/MEIP), while the bad-CRC image prints
  `BOOT: CRC FAIL` with no scheduler output. The on-board bring-up runbook is in
  `soc/docs/fpga_pynq_z2.md`. (This board bring-up used the ENABLE_RVC=0 /
  rv32im firmware configuration.)
- RVC/Zce enabled SoC-wide. `m32_soc_axi_top`/`m32_soc_top` (and the PYNQ-Z2
  build) now default `ENABLE_RVC=1`, and the SoC firmware is built for
  `rv32im_zce` (the FreeRTOS demo/dhrystone/boot-ROM images; e.g. the FreeRTOS
  prologues now use `cm.push`/`cm.popret`). `misa` accordingly advertises the C
  extension (`0x40001104`; the earlier debug bring-up read `0x40001100` with RVC
  off). The extra RVC/Zce decode logic on the single-cycle multiply-to-writeback
  path collapsed routed setup slack to WNS `0.004 ns` under the default
  implementation flow, so the flow now uses timing-driven directives
  (`place_design ExtraTimingOpt`, `route_design Explore`, `AggressiveExplore`
  `phys_opt_design`); this is a pure back-end change (no RTL, CPI unchanged) and
  the `fpga-freertos-demo-flash-debug-bit` bitstream re-closes 50 MHz timing at
  WNS `0.168 ns`, WHS `0.024 ns`, 0 combinational loops, DRC clean. Full sim
  regress and the FreeRTOS/core-dump/CRC smokes stay green; on-board
  re-verification of this RVC/Zce bitstream is pending.
- CoreMark benchmark (`sw/sdk/app/coremark`, vendored EEMBC v1.0). Two flash
  images, both booted through the CRC/quad-XIP boot ROM: a BRAM-resident image
  (`fpga-coremark-flash-*`) and a TCM-resident image (`fpga-coremark-tcm-flash-*`,
  `.text`->ITCM `0x80010000`, data->DTCM `0x80020000`). The port reports the
  end-to-end score and a `Perf: cycles=.. instret=.. CPI=..` line read from
  `mcycle`/`minstret`.
- Instruction-fetch throughput fixes in `m32_ifetch_prefetch_buffer`. (1) Hit
  matching is word-granular (`addr[31:2]`) so an upper-halfword compressed fetch
  hits the word already fetched for PC instead of forcing a redundant re-fetch.
  (2) A simultaneous FIFO pop and refill is netted explicitly so the consumed
  word is not left stuck at the head. Together these bring straight-line RVC
  fetch to parity with non-compressed (probe CPI 1.67 -> 1.01) and roughly
  halved BRAM CoreMark CPI.
- Branch prediction (BTB + 2-bit BHT), single-issue-friendly. Fetch redirect is
  reworked to be misprediction-based (`commit_mispredict = commit_next_pc !=
  predicted_next_pc`); a 64-entry direct-mapped table predicts direct PC-relative
  branches/jumps and steers the next fetch PC on predict-taken. Speculation is
  one instruction deep, so no wrong-path state commits and Spike lockstep is
  bit-identical with prediction on/off (only cycle counts change). The predictor
  indexes by the instruction's own PC so cross-word RVC branches are predicted.
  On PYNQ-Z2 at 50 MHz (`fpga-freertos-demo-flash-debug-bit`, WNS `0.041 ns`,
  worst path is a debug-module path, not the BTB), CoreMark is validated on
  both images:

  | Image | CPI (pre-predictor) | CPI (BTB+BHT) | CoreMark/MHz |
  |-------|--------------------|--------------|--------------|
  | TCM   | 1.811              | **1.694**    | 2.037        |
  | BRAM  | ~2.59 (sim)         | **2.459**    | 1.403        |

  TCM is ~1.45x faster than BRAM at the same instruction count (the difference
  is the multi-cycle AXI fetch/data path vs single-cycle TCM). The predictor
  adds ~+6.9% on the TCM image. CoreMark's taken redirects are almost entirely
  conditional branches (dynamic returns are negligible), so a return-address
  stack would add little; the remaining lever is hiding the predicted
  target-fetch latency.
- Add PS DDR bridge only after the basic SoC is stable.

Exit criteria:

- FPGA image runs bare-metal smoke firmware.
- DDR access, if enabled, goes through Zynq PS DDR controller via PS-PL AXI.
