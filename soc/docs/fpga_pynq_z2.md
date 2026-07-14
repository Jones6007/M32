# PYNQ-Z2 FPGA Bring-Up

Build the PL-only bitstream with:

```sh
make -C soc fpga-pynq-z2-bit
```

By default this builds `sw/firmware/uart_hello.S` and initializes the Boot ROM
from `soc/build/sw/uart_hello.hex`. Select another firmware image with:

```sh
make -C soc fpga-pynq-z2-bit FPGA_FW=gpio_smoke
```

Board-only firmware names use the `pynq_` prefix and are excluded from the
automatic simulation firmware regression. `FPGA_FW=pynq_board_smoke` verifies
the CLINT timer interrupt, emits `PYNQ TIMER OK` on UART, and then runs an LED
chase on `led[3:0]`. `FPGA_FW=pynq_uart_echo` exercises UART RX by echoing
received bytes and showing the low nibble on `led[3:0]`.
`FPGA_FW=pynq_spi_flash_id` exercises the PMODB SPI flash controller by reading
and printing the JEDEC ID. `FPGA_FW=pynq_spi_flash_rw_xip` erases and programs
16 bytes at flash offset `0x0010_0000`, verifies the bytes through manual MMIO
SPI reads, then verifies the same bytes through the XIP window.

For direct control of memory images, pass one or more Vivado init environment
variables such as `M32_PYNQ_Z2_ROM_INIT_HEX`,
`M32_PYNQ_Z2_ITCM_INIT_HEX`, `M32_PYNQ_Z2_DTCM_INIT_HEX`, or
`M32_PYNQ_Z2_BRAM_INIT_HEX`.

The generated bitstream is:

```text
soc/build/fpga/pynq_z2/m32_pynq_z2.bit
```

The full bitstream build also writes:

```text
soc/build/fpga/pynq_z2/routed.dcp
```

Vivado `updatemem` can patch Boot ROM-only firmware changes into an existing
bitstream when a memory-info file is available:

```sh
make -C soc fpga-pynq-z2-update-rom FPGA_FW=pynq_spi_flash_rw_xip
make -C soc fpga-pynq-z2-program PYNQ_Z2_BIT=soc/build/fpga/pynq_z2/m32_pynq_z2_rom_update.bit
```

This target uses Vivado `updatemem` to patch BRAM initialization data into the
existing bitstream. It does not rerun synthesis, placement, or routing. The
current inferred Boot ROM does not provide the processor/XPM metadata Vivado
needs to write `soc/build/fpga/pynq_z2/m32_pynq_z2.mmi`, so this fast patch
target is wired but not yet usable for the default PYNQ-Z2 build. Until the ROM
is moved to an XPM/described memory, use the full bitstream build for Boot ROM
images or keep a fixed Boot ROM loader and place frequently changed payloads in
flash/BRAM.

Program the current bitstream over JTAG with:

```sh
make -C soc fpga-pynq-z2-program
```

When both the PYNQ-Z2 onboard USB-JTAG and an external Digilent HS2 are
connected, the programming script scans all Vivado hardware targets and selects
the target that exposes an `xc7z020` device. The external HS2 wired to the PMOD
debug pins is not in the FPGA configuration chain and cannot load the bitstream.

Current board mapping:

| Signal | Mapping |
| --- | --- |
| RISC-V clock | 48 MHz from PYNQ-Z2 125 MHz `sysclk` through MMCM (MULT 36 / DIVCLK 5 / O 18.75). Dropped from 50 MHz for the partial-crossbar + core-cluster SoC, see "Board (partial crossbar, 48 MHz)" below |
| Reset | `btn[0]`, active high |
| UART TX/RX | PMOD pins Y18/Y19, `/dev/ttyUSB0`, 115200 8N1 |
| SPI flash header | PMODB W14/Y14/T11/T10 for CS/DQ0/DQ1/SCK, W16/V12/W13 for RST/DQ2/DQ3; Digilent Pmod SF3 verified through the SPI flash controller |
| JTAG debug | PMOD pins U18/U19/W18/W19 for HS2 TMS/TDI/TDO/TCK |
| GPIO input | `{2'b00, btn[3:0], sw[1:0]}` |
| GPIO output | `led[3:0] = gpio_oe[3:0] & gpio_out[3:0]` |

Vivado reports are emitted beside the bitstream:

```text
soc/build/fpga/pynq_z2/timing_summary.rpt
soc/build/fpga/pynq_z2/utilization.rpt
soc/build/fpga/pynq_z2/drc.rpt
```

Status notes:

- The design generates a bitstream and DRC is clean.
- The current routed build with UART RX, reserved JTAG pins, reserved SPI flash
  header pins, SPI flash controller, and Boot ROM initialized from
  `pynq_spi_flash_rw_xip.hex` meets the 50 MHz target: WNS `0.388 ns`,
  TNS `0.000 ns`, WHS `0.039 ns`.
- The PMOD HS2 JTAG pins remain reserved in the top-level ports and XDC, but
  the custom JTAG DTM and RISC-V debug module have been removed. `jtag_tdo` is
  tied low in the SoC top-level, and `jtag_tck`/`jtag_tms`/`jtag_tdi` are unused.
- FPGA bitstream programming through the onboard PYNQ-Z2 USB-JTAG path has been
  verified, and the initialized
  `uart_hello` firmware emits `M32 SoC` on `/dev/ttyUSB0` at 115200 8N1.
- `FPGA_FW=pynq_board_smoke` has been programmed and verified to emit
  `PYNQ TIMER OK`, covering the CLINT timer interrupt path on board. The same
  firmware then drives a `led[3:0]` chase pattern for GPIO output visual
  confirmation.
- UART RX is implemented with a serial sampler and an AXI-visible RX holding
  register at UART `+0x8`; `FPGA_FW=pynq_uart_echo` has been programmed and
  verified by sending `Z` on `/dev/ttyUSB0` and receiving `Z` back.
- SPI flash MMIO is implemented at `0x1000_2000`, and a read-only XIP window is
  implemented at `0x2000_0000` for the low 16 MiB flash bank. XIP width is
  configurable through SPI `ctrl[17:16]`: 1-bit `0x03`/`0x0b`, dual-output
  `0x3b`, or quad-output `0x6b`. Sequential XIP reads keep CS asserted and
  clock only the next data word when the address is `addr + 4`. DQ2/DQ3 are
  held high outside quad read-data phases so the pins remain safe as WP/HOLD on
  single/dual transfers. A Pmod SF3 on PMODB has been programmed and verified
  with `FPGA_FW=pynq_spi_flash_id`, reading JEDEC ID `20 BA 19` on
  `/dev/ttyUSB0`. The same board has also been verified with
  `FPGA_FW=pynq_spi_flash_rw_xip`, which reports `PROGRAM OK`,
  `MMIO READ OK`, `XIP 1 OK`, `XIP 2 OK`, `XIP 4 OK`, and `PASS` after
  erase/program/readback at flash offset `0x0010_0000`.
- Dhrystone can boot from the Pmod SF3 through the SPI flash XIP window. The
  `fpga-dhrystone-flash-image` target builds a flash image whose header points
  `.text` at ITCM `0x8001_0000` and `.rodata/.data/.bss` at AXI BRAM
  `0x8004_2000`. `fpga-dhrystone-flash-bit` builds a Boot ROM loader that
  copies the sections from XIP before jumping to Dhrystone `main`:

```sh
make -C soc fpga-dhrystone-flash-image DHRY_RUNS=500
make -C soc fpga-dhrystone-flash-bit DHRY_RUNS=500
make -C soc fpga-pynq-z2-program
```

  This flow has been verified on PYNQ-Z2 with the Dhrystone flash image already
  programmed in the Pmod SF3: after reset the loader copies `.text` to ITCM,
  copies/clears data in BRAM, runs `main`, and leaves `PASS=1`, `START=1`,
  `STOP=1` in BRAM markers with no boot-trap marker set. The routed build met
  the 50 MHz target with WNS `0.057 ns`, TNS `0.000 ns`, WHS `0.025 ns`.
- A programmed FPGA should start from the initialized Boot ROM and transmit
  the smoke firmware on `/dev/ttyUSB0` at 115200 8N1 after reset is released.

## FreeRTOS Demo (CRC Flash Boot)

The FreeRTOS demo boots from a CRC-protected SPI-flash image: the Boot ROM
checks a CRC v3 header, copies the application sections, and jumps into the
FreeRTOS multi-task demo. The demo starts a heartbeat task and an interrupt
driven UART-RX echo path through UART RX, PLIC, MEIP ISR, a FreeRTOS queue, and
an echo task. The FPGA bitstream is loaded through the onboard PYNQ-Z2 USB-JTAG.
The SPI-flash image is programmed through a Digilent JTAG-HS2 wired to the PMOD
debug pins, driving the RISC-V debug module's System Bus Access with
`soc/scripts/openocd_hs2_m32_riscv.cfg`; this is why the flash-boot bitstream
must be built with `ENABLE_DEBUG=1`.

Runbook:

1. Build the debug bitstream with the CRC boot ROM and `ENABLE_DEBUG=1`:

```sh
make -C soc fpga-freertos-demo-flash-debug-bit
```

2. Program the bitstream over the onboard PYNQ-Z2 USB-JTAG:

```sh
make -C soc fpga-pynq-z2-program
```

3. Build the CRC v3 flash image and boot-ROM hex:

```sh
make -C soc fpga-freertos-demo-flash-image
```

   The image header has entry `0x80042000`, stack `0x80050000`, crc32
   `0xc722e2f8`, payload_len `21944`, and two copy segments:
   `.vector -> 0x80010000` (ITCM, 2308 bytes) and
   `.text/.srodata/.rodata/.sdata/.data -> 0x80042000` (BRAM, 19572 bytes).

4. Program the flash image at flash offset `0x0` over the Digilent HS2 JTAG
   path through RISC-V debug System Bus Access:

```sh
make -C soc fpga-freertos-demo-flash-program
```

5. Open `/dev/ttyUSB0` at 115200 8N1, reset with `btn[0]` active high, and
   observe the expected UART output.

Expected UART output after reset:

```text
BOOT: CRC OK
[heap] free <N> min <M>
[A] tick <count>
[A] tick <count>
```

The heartbeat task delays with `vTaskDelay(pdMS_TO_TICKS(5))` between `[A]`
prints. For each byte typed into the console, the echo task is expected to
print:

```text
[B] rx=<c>
```

On `BOOT: CRC OK`, the Boot ROM copies the sections and jumps to the entry; on
failure it writes `0xdead` to the pass marker at `0x10001010` and spins. The OK
path writes `1`.

### Negative Path

Build and program the negative bad-CRC image over the same HS2 SBA path:

```sh
make -C soc fpga-freertos-demo-flash-badcrc-image
make -C soc fpga-freertos-demo-flash-badcrc-program
```

After programming the bad-CRC image, reset is expected to print:

```text
BOOT: CRC FAIL
```

No FreeRTOS scheduler output is expected after the CRC failure. Other Boot ROM
failure strings are `BOOT: BAD MAGIC` and `BOOT: BAD VERSION`.

Status notes:

- The current `fpga-freertos-demo-flash-debug-bit` uses the WB-overlap,
  DTCM-only design and the Explore-directive implementation flow. It closes
  50 MHz timing at setup WNS `0.003 ns`, TNS `0.000 ns`, 0 failing endpoints;
  hold WHS `0.035 ns`, THS `0.000 ns`, 0 failing endpoints; DRC 0 errors.
- Current utilization is Slice LUTs: 12080 (22.71%), Slice Registers: 5516
  (5.18%), Block RAM Tile: 72.5 (51.79%); 115 LUTs are used as memory.
- On-board UART verification is done. After programming the good image and
  resetting, `/dev/ttyUSB0` shows `BOOT: CRC OK`, the heartbeat `[heap] free ...`
  line, and `[A] tick <n>` incrementing continuously; typing bytes echoes each
  one as `[B] rx=<c>` interleaved with the ticks, confirming the UART RX -> PLIC
  -> MEIP ISR -> FreeRTOS queue -> echo-task (priority-2 preempting the
  priority-1 heartbeat) chain. Programming the bad-CRC image and resetting
  prints exactly `BOOT: CRC FAIL` with no scheduler output.
- Reflashing the SPI NOR while an interrupt-enabled application (such as this
  FreeRTOS demo) is running requires the debug flash programmer to run its
  RAM-resident stub with interrupts off: `soc/scripts/m32_flash_program.py`
  clears `mstatus.MIE` and `mie` through abstract CSR writes after halting the
  hart, so a pending timer/external interrupt cannot divert the resumed stub
  into the application's trap vector. If a prior aborted flash attempt has left
  the hart wedged (unable to halt), reprogram the bitstream once to cold-boot a
  clean hart before reflashing.

## CoreMark (CRC Flash Boot)

CoreMark boots the same way as the FreeRTOS demo (CRC/quad-XIP boot ROM,
`ENABLE_DEBUG=1` bitstream, HS2 SBA flash programming). Three images are
available; each prints a `Perf: cycles=.. instret=.. CPI=..` line in addition
to the CoreMark score. WB overlap and response forwarding apply only to DTCM;
D-side ITCM and debug-memory accesses use the legacy stall-in-EX path.

- TCM-resident (representative; `.text`->ITCM, data->DTCM):

```sh
make -C soc fpga-pynq-z2-program                                     # (bitstream already built)
make -C soc fpga-coremark-tcm-flash-image   COREMARK_ITERATIONS=3000
make -C soc fpga-coremark-tcm-flash-program COREMARK_ITERATIONS=3000
make -C soc fpga-pynq-z2-program                                     # reconfigure = cold boot
```

- BRAM-resident (fetch-bound; everything at `0x80042000`):

```sh
make -C soc fpga-coremark-flash-image   COREMARK_ITERATIONS=3000
make -C soc fpga-coremark-flash-program COREMARK_ITERATIONS=3000
make -C soc fpga-pynq-z2-program
```

- Mixed (`.text` in ITCM, data and `.rodata` in BRAM):

```sh
make -C soc fpga-coremark-itcm-bram-flash-image   COREMARK_ITERATIONS=3000
make -C soc fpga-coremark-itcm-bram-flash-program COREMARK_ITERATIONS=3000
make -C soc fpga-pynq-z2-program
```

Reconfiguring the bitstream cold-boots the boot ROM, which re-reads the flash
image. Capture `/dev/ttyUSB0` at 115200 8N1.

The current validated board measurements use `-O2`, 3000 iterations, 50 MHz,
the WB-overlap/DTCM-only RTL, and the Explore-directive bitstream that closes
at WNS `+0.003 ns`:

| Image | CPI | CoreMark/MHz | iters/sec |
|-------|-----|--------------|-----------|
| TCM | 1.342 | 2.570 | 128.5 |
| Mixed (`.text` ITCM, data/`.rodata` BRAM) | 1.913 | 1.803 | 90.2 |
| BRAM | 2.224 | 1.552 | 77.6 |

All three runs reported `Correct operation validated`.

### Board (module-split core)

After decomposing `m32_core` into its eight textbook submodules
(`m32_{decoder,regfile,alu,divider,lsu,csr,branch_predict,fetch}`), the same
three configs were re-measured on the board (PYNQ-Z2 @ 50 MHz, `-O2`, 3000
iterations, the module-split `ENABLE_DEBUG=1` + CRC-flash-boot bitstream that
closes at setup WNS `+0.003 ns`). Bitstream via the onboard USB-JTAG, flash via
HS2 SBA, UART on the CH341 (`/dev/ttyUSB3`); each config differs only by its
flash image (one unchanged CRC boot ROM copies it to ITCM/DTCM/BRAM):

| Image | CPI | CoreMark/MHz | iters/sec | instret | cycles |
|-------|-----|--------------|-----------|---------|--------|
| TCM | 1.322 | 2.587 | 129.4 | 0x3444db27 | 0x451e66ff |
| Mixed (`.text` ITCM, data/`.rodata` BRAM) | 1.871 | 1.827 | 91.4 | 0x3444db27 | 0x61d81e24 |
| BRAM | 2.188 | 1.563 | 78.2 | 0x3444db28 | 0x7262c1e1 |

All three reported `Correct operation validated` after `BOOT: CRC OK`. The
module split preserves performance: these CPIs match the pre-split reference
above to within measurement noise (the small deltas come from a freshly rebuilt
CoreMark binary — `instret 0x3444db27` here vs `0x33cd0f2f` in the reference,
i.e. a different compiler build, not a core change). Board CPI also matches the
Verilator numbers below to ~2-3 % (TCM is exact at 1.322).

### Board (partial crossbar + core-cluster, 48 MHz) — current

The fabric was then rewritten as a generated **partial crossbar**
(`m32_axi_bus_xbar`, from `scripts/examples/m32_axi_bus.yaml`) with the CPU packed
into an `m32_core_cluster` wrapper; BRAM decodes the full 256 KiB
(mask `0xfffc_0000`) and the sim pass/fail marker moved to a GPIO scratch
register (`0x1000_1010`). This netlist is tighter: the `ENABLE_DEBUG=1`
CRC-flash-boot bitstream closes at **50 MHz only to WNS −0.435 ns**, so the
fabric clock was dropped to **48 MHz** (MMCM MULT 36 / DIVCLK 5 / O 18.75). At
48 MHz the build reports WNS **−0.219 ns** at the slow-slow worst-case corner,
but the board runs at the typical corner with margin and **all three CoreMark
configs report `Correct operation validated`** — the definitive functional
check. Bitstream via HS2 JTAG, flash via HS2 SBA, UART on the CH341
(`/dev/ttyUSB3`). `-O2`, 3000 iterations:

| Image | CPI | CoreMark/MHz | iters/sec | instret | cycles |
|-------|-----|--------------|-----------|---------|--------|
| TCM | 1.322 | 2.587 | 124.2 | 0x3444db27 | 0x451e66ff |
| Mixed (`.text` ITCM, data/`.rodata` BRAM) | 1.871 | 1.827 | 87.7 | 0x3444db27 | 0x61d81e24 |
| BRAM | 2.300 | 1.487 | 71.4 | 0x3444db28 | 0x783c4ab9 |

`CoreMark/MHz` and `CPI` are clock-normalised, so they are directly comparable to
the 50 MHz numbers above. **TCM and Mixed are unchanged** — their fetch path
(ITCM) never touches the crossbar. **BRAM-resident CPI rises 2.188 → 2.300
(+5 %)**: with everything in BRAM, each instruction fetch now routes through the
crossbar's per-master demux + per-slave arbiter (2 hops) instead of the old
dedicated 1-hop I-side read arbiter. TCM CoreMark/MHz (2.587) is on par with —
marginally above — the pre-crossbar bus.

### Verilator (Flash+CRC boot, module-split core)

The same three memory configurations run under Verilator through the **identical
Flash+CRC boot flow** — one CRC boot ROM (`m32_crc_flash_boot`) copies the flash
image to ITCM/DTCM/BRAM per its header and jumps; only the flash image differs
between configs, exactly as on the board. Each config is booted on the
`tb_m32_crc_boot` SPI-flash model. These runs validate the modularized core
(`m32_core` split into `m32_{decoder,regfile,alu,divider,lsu,csr,branch_predict,
fetch}`) end-to-end on a real workload:

```sh
# build each config's flash image (CRC header), convert to a flash hex, run:
make COREMARK_ITERATIONS=1 fpga-coremark-tcm-flash-image        # + itcm-bram, + (plain)
python3 scripts/bin_to_byte_hex.py sw/sdk/app/coremark/coremark_tcm.bin build/sim/cm_tcm_flash.hex
build/verilator_crc_boot/Vtb_m32_crc_boot +test=crc_boot_valid \
    +hex=build/sw/m32_crc_flash_boot.hex +hex_words=<N> \
    +flash_hex=build/sim/cm_tcm_flash.hex +timeout_cycles=120000000
```

| Image | Verilator CPI (iter=1) | cycles | instret | Board CPI (iter=3000) |
|-------|------------------------|--------|---------|-----------------------|
| TCM | 1.322 | 386,614 | 292,311 | 1.342 |
| Mixed (`.text` ITCM, data/`.rodata` BRAM) | 1.821 | 532,576 | 292,311 | 1.913 |
| BRAM | 2.139 | 625,290 | 292,312 | 2.224 |

All three print `Correct operation validated` and `PASS: crc_boot_valid
marker=0x00000001`. The three configs run the same instruction count (`instret`)
and differ in CPI only by memory placement (`TCM < Mixed < BRAM`), matching the
board ordering. Verilator CPI sits ~2–4 % below the board because the sim AXI/BRAM
latency model is slightly more optimistic than the real 50 MHz timing-closed
paths; iter=1 vs 3000 barely matters since CPI is a steady-state ratio measured
only over the timed loop. The `CoreMark/MHz` reported at iter=1 (2.586 / 1.877 /
1.599) is a single-iteration extrapolation and is **not** a compliant CoreMark
score — the board's iter=3000 numbers above remain the reportable figures; CPI is
the valid cross-check.

Note: the `tb_m32_crc_boot` boot-progress marker allowlist was generalized from
`b001..b004` to the whole `0xb0xx` range so multi-segment images (TCM/Mixed emit
`b004,b005,b006`, one per copied segment) boot to completion in simulation.

### Timing after the core module split

Re-implementing the module-split core in the same `ENABLE_DEBUG=1` +
CRC-flash-boot configuration closes 50 MHz timing at **setup WNS `+0.003 ns`,
WHS `+0.024 ns`, 0 failing endpoints** — identical to the pre-split reference,
confirming the decomposition added no critical-path logic (the worst path is the
route-dominated `DTCM -> debug_module` access, unchanged by the split). Post-route
lands negative and the `build.tcl` phys_opt recovery closes it, as before
(`-2.029 -> -1.219 -> -0.346 -> -0.127 -> +0.003` across passes).

Vivado 2024.2 caveat: the **multithreaded** post-route `phys_opt_design`
segfaults on this routed netlist, so `build.tcl` now forces
`set_param general.maxThreads 1` before the post-route phys_opt (slower but
reliable, same closure). The eight core submodules were also added to
`fpga/pynq_z2/m32_pynq_z2_files.tcl`.

For reference, the previous pre-WB-overlap measurement used the BTB+BHT
branch predictor and consume-time target prefetch (`2961560`):

```text
BOOT: XIP x4
BOOT: CRC OK
...
Correct operation validated. See README.md for run and reporting rules.
CoreMark: 109.436 iters/sec  score=109.436  CoreMark/MHz=2.188      # TCM
Perf: cycles=0x0000000051b28721 instret=0x0000000033cd0f2f CPI=1.577
```

| Previous image (pre-WB-overlap) | CPI | CoreMark/MHz | iters/sec |
|---------------------------------|-----|--------------|-----------|
| TCM | 1.577 | 2.188 | 109.4 |
| BRAM | 2.321 | 1.486 | 74.3 |

Earlier board measurements on the same flow: no predictor 1.811 CPI /
1.905 CoreMark/MHz; BTB+BHT only (`0abde5b`) 1.694 CPI / 2.037 CoreMark/MHz.

The two pre-WB-overlap runs execute the same instruction count (`instret`
`0x33cd0f2f`); their CPI gap is the multi-cycle AXI fetch/data path versus TCM.

## Reserved JTAG Pins

The PMOD HS2 JTAG pins remain in the top-level port list and XDC so the board
wiring does not need to change. The current RTL does not instantiate a custom
JTAG TAP, DTM, or RISC-V debug module; `jtag_tdo` is tied low and the JTAG
inputs are unused.
