# M32 Memory Map

This file is the working memory map document. Keep it synchronized with RTL decode,
linker scripts, firmware headers, and `AGENT.md`.

| Region | Base | Size | Bus | Notes |
| --- | --- | --- | --- | --- |
| Boot ROM | `0x8000_0000` | 8 KiB target | AXI4-Lite wrapper available plus local fetch port | Reset fetch target; AXI-backed SoC firmware smoke should fetch through `m32_ifetch_prefetch_buffer`, I-side AXI read adapter, ROM read arbiter, and the Boot ROM AXI read port; AXI read path supports back-to-back reads |
| ITCM | `0x8001_0000` | 16 KiB | core-local target | Instruction TCM target. `m32_tcm` is implemented and used by the direct SoC local path behind `m32_ifetch_prefetch_buffer`; the AXI-backed SoC also decodes this range before the I-side AXI adapter. The AXI-backed top gives D-side accesses priority on the shared ITCM port so Boot ROM can copy `.text` into ITCM before jumping there. |
| DTCM | `0x8002_0000` | 16 KiB | core-local target | Data TCM target. `m32_tcm` is implemented and used by the direct SoC local path; the AXI-backed SoC also decodes this range before the LSU AXI adapter. |
| BRAM | `0x8004_0000` | 256 KiB (decode mask `0xfffc_0000`) | AXI4-Lite | Firmware/data memory behind the partial crossbar; read/write paths support back-to-back accepts when response ready remains asserted |
| CLINT | `0x0200_0000` | 64 KiB | AXI4-Lite | Timer/software interrupt; SiFive-style offsets implemented by `m32_clint_axi`; MSIP and MTIP are wired in `m32_soc_axi_top` |
| PLIC | `0x0c00_0000` | 16 MiB | AXI4-Lite | RISC-V PLIC (`m32_plic_axi`), 32 sources, single M-mode context; priority/pending/enable/threshold/claim/complete; drives the core external interrupt (MEIP). UART = source 1 |
| UART | `0x1000_0000` | 4 KiB | AXI4-Lite (`m32_uart16550`) | 16550A console, word-strided (reg-shift=2): `+0x0` THR/RBR (DLL if DLAB), `+0x4` IER (DLM if DLAB), `+0x8` IIR/FCR, `+0xC` LCR, `+0x10` MCR, `+0x14` LSR, `+0x18` MSR, `+0x1C` SCR. 16-byte RX/TX FIFOs; `irq` -> PLIC source 1 |
| GPIO | `0x1000_1000` | 4 KiB | AXI4-Lite | Board GPIO; `+0x0` OUT, `+0x4` OE, `+0x8` synchronized IN, `+0x10` simulation pass/fail scratch register (writing pulses `sim_pass_valid`/`sim_pass_value`) |
| PWM0 | TBD | TBD | AXI4-Lite | PWM channel 0 |
| PWM1 | TBD | TBD | AXI4-Lite | PWM channel 1 |
| SPI flash controller | `0x1000_2000` | 4 KiB | AXI4-Lite | SPI NOR control/status window |
| SPI flash XIP | `0x2000_0000` | 16 MiB | AXI4-Lite read-only target | Execute-in-place window over the low flash bank using configurable 1-bit, dual-output, or quad-output SPI NOR reads; instruction fetch is supported (a 2x1 read arbiter merges the I-side with D-side reads), so code can execute directly from flash |
| I2C controller | TBD | TBD | AXI4-Lite | I2C master |
| XADC / ADC | TBD | TBD | AXI4-Lite | PYNQ-Z2 XADC wrapper |
| PS DDR bridge | TBD | 512 MiB on PYNQ-Z2 | AXI via PS | Optional |

Open decisions:

- Target reset vector: `0x8000_0000`
- Target firmware link address: `0x8000_0000` for Boot ROM images
- TCM address mapping: ITCM `0x8001_0000`, DTCM `0x8002_0000`
- Unmapped access response: `DECERR` (`2'b11`) in the current AXI interconnect smoke
- AXI response policy: implemented peripherals return `OKAY`, Boot ROM writes
  return `SLVERR`, and unmapped AXI decode returns `DECERR`.
- Simulation pass/fail signalling: firmware, core regression, compliance-style, and generated arch-test paths store `1` to the GPIO scratch register at `0x1000_1010` (GPIO `+0x10`). This is a real peripheral register, not a reserved hole in RAM; the flat core testbench and the SoC both observe writes to it. `0xffff_ffff`/`-1` signals fail.

SPI flash controller register offsets:

| Offset | Register | Width | Notes |
| --- | --- | --- | --- |
| `0x0000` | `ctrl` | 32-bit | bits `[15:0]` are the SPI half-period divider; bits `[17:16]` select XIP width (`0` 1-bit, `1` dual-output, `2` quad-output, `3` reserved and coerced to 1-bit); bit `18` enables 1-bit fast-read; reset value is `4` |
| `0x0004` | `status` | 32-bit | bit 0 CS asserted, bit 1 SPI busy, bit 2 MMIO byte done, bit 3 RX byte valid |
| `0x0008` | `txrx` | 8-bit payload in 32-bit word | write starts one manual SPI byte transfer; read returns the last RX byte |
| `0x000c` | `cs` | 1-bit payload in 32-bit word | write bit 0 asserts/deasserts chip select for manual MMIO transfers |

The XIP window is read-only and is intended for bring-up and booting from the
low 16 MiB flash address range. XIP command selection is controlled by `ctrl`:
1-bit normal read uses `0x03` with no dummy byte, 1-bit fast-read uses `0x0b`
with one dummy byte, dual-output read uses `0x3b` with one dummy byte, and
quad-output read uses `0x6b` with one dummy byte. Command and address phases
are still single-bit on DQ0; only the read-data phase widens to DQ[1:0] or
DQ[3:0].

The controller keeps CS asserted after an XIP word read and treats the next
`addr + 4` XIP read as a continuous stream hit. Stream hits do not resend
command, address, or dummy cycles; they only clock the next 32-bit data word.
A non-contiguous XIP address, XIP mode change, XIP write, or SPI MMIO write
breaks the stream and forces the next XIP read to start with command/address
again. This is a conservative linear-read XIP mode and does not rely on
vendor-specific continuous-read mode bits.

On PYNQ-Z2 with a Digilent Pmod SF3 attached to PMODB,
`FPGA_FW=pynq_spi_flash_rw_xip` verifies the manual SPI program path and XIP
read path by erasing and programming 16 bytes at flash offset `0x0010_0000`,
reading them back through SPI MMIO, and reading the same words through
`0x2010_0000` in 1-bit, dual-output, and quad-output XIP modes. The verified
UART sequence is `PROGRAM OK`, `MMIO READ OK`, `XIP 1 OK`, `XIP 2 OK`,
`XIP 4 OK`, and `PASS`.

Pmod SF3 boards populated with a 256 Mbit SPI NOR need 4-byte addressing or a
bank/extended-address register sequence to reach the upper half of the device;
that is not enabled yet.

The board flash-programming flow uses the debug-enabled SoC bitstream and the
`fpga-flash-program` OpenOCD/SBA helper. SPI flash contents may also be updated
by firmware running on the core or by an external SPI flash programming path.

CRC flash boot uses flash offset `0x0000_0000` for an M32 v3 image header,
followed by a segment table and packed section payloads. The Boot ROM loader
reads the image through SPI flash XIP, validates the header and CRC, copies or
zeros each segment, and jumps to the payload entry point.

M32 v3 flash image header:

| Offset | Field | Value / Notes |
| --- | --- | --- |
| `0x00` | `magic` | `0x4459_324d` (`M32D`) |
| `0x04` | `version` | `3` |
| `0x08` | `entry` | Payload entry point |
| `0x0c` | `stack_top` | Stack pointer installed before `jalr` to `entry` |
| `0x10` | `segment_count` | Number of 16-byte segment descriptors |
| `0x14` | `crc32` | IEEE CRC-32 of the image with this 32-bit field treated as zero |
| `0x18` | `payload_len` | Total image length covered by CRC, including header, segment table, padding, and payload bytes |
| `0x1c` | Reserved | Must be ignored by current loader |

Each v3 segment descriptor is 16 bytes:

| Offset | Field | Notes |
| --- | --- | --- |
| `0x00` | `dst` | Destination address in ITCM, DTCM, or BRAM |
| `0x04` | `size` | Number of bytes to copy or zero |
| `0x08` | `flash_off` | Source flash offset for copy segments |
| `0x0c` | `flags` | bit 0 = zero-fill segment; otherwise copy from flash |

The CRC-32 coverage rule is the whole image from offset `0` through
`payload_len - 1`, with bytes `0x14..0x17` treated as zero while calculating
the CRC. `payload_len` must be large enough to include the header and segment
table, must not exceed 16 MiB, and must be 4-byte aligned.

The loader writes boot trap state and timing markers in BRAM, and the final
pass/fail result to the GPIO scratch register:

| Address | Use |
| --- | --- |
| `0x8004_0fd0` | Boot trap `mcause` |
| `0x8004_0fd4` | Boot trap `mepc` |
| `0x8004_0fd8` | Boot trap `mtval` |
| `0x8004_0fe0` | Dhrystone timed-region start marker |
| `0x8004_0fe4` | Dhrystone timed-region stop marker |
| `0x1000_1010` (GPIO scratch) | Boot/payload pass or fail marker; `1` = payload pass, `0xdead_0001` = bad magic, `0xdead_0002` = bad version, `0xdead_0003` = bad segment count, `0xdead_0004` = CRC fail, `0xdead_0005` = bad `payload_len` |

M32 SDK + FreeRTOS:

| Component | Path | Notes |
| --- | --- | --- |
| SDK build include | `sw/sdk/mk/m32_sdk.mk` | App targets for `build`, CRC v3 `image`, bad-CRC image, board `flash`, and debug-enabled bitstream |
| BSP | `sw/sdk/bsp/` | Memory map headers, UART/PLIC/CLINT helpers, trap/core dump support, FreeRTOS hooks/runtime |
| Startup and linker | `sw/sdk/startup/crt0.S`, `sw/sdk/ld/m32_freertos.ld` | Initializes C runtime, places `.vector` in ITCM, ISR data in DTCM, and text/data in BRAM |
| FreeRTOS port | `sw/sdk/freertos/` | Vendored kernel plus M32 RISC-V port configuration |
| Example apps | `sw/sdk/app/` | FreeRTOS tick/demo/fault apps and bare-metal fault/core-dump smoke apps |

CLINT register offsets:

| Offset | Register | Width | Notes |
| --- | --- | --- | --- |
| `0x0000` | `msip` | 32-bit | bit 0 drives `software_irq` into the core machine software interrupt path |
| `0x4000` | `mtimecmp[31:0]` | 32-bit | byte strobes supported |
| `0x4004` | `mtimecmp[63:32]` | 32-bit | byte strobes supported |
| `0xbff8` | `mtime[31:0]` | 32-bit | writable for simulation/firmware setup; byte strobes supported |
| `0xbffc` | `mtime[63:32]` | 32-bit | writable for simulation/firmware setup; byte strobes supported |

Transition status:

- Central Verilog constants live in `soc/rtl/m32_memory_map.vh`.
- `m32_core` has a `RESET_VECTOR` parameter whose default is `0x8000_0000`.
- AXI-backed SoC top (`m32_soc_axi_top`) uses the target reset vector, Boot
  ROM, 16 KiB ITCM, 16 KiB DTCM, BRAM, CLINT, UART, GPIO, SPI flash MMIO, SPI
  flash XIP, and firmware magic addresses. ITCM/DTCM decode happens before the
  I-side/LSU AXI adapters.
- Direct SoC top uses `m32_tcm` instances for 16 KiB local instruction/data
  storage; its instruction fetch path goes through
  `m32_ifetch_prefetch_buffer`.
  Core/compliance testbenches still use local arrays indexed by low address
  bits.
- Firmware/test image generation emits raw ROM contents linked at `0x8000_0000`; a fuller linker-script based ROM/data image flow remains a later slice.
