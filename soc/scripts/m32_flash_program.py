#!/usr/bin/env python3
"""Program M32 PMOD SPI flash through OpenOCD and the RAM-resident programmer."""

from __future__ import annotations

import argparse
import math
import os
import re
import subprocess
import sys
from pathlib import Path


CTRL_MAGIC = 0x4D333246
STATUS_DONE = 0x444F4E45
BRAM_BASE = 0x80040000
PAYLOAD_ADDR = 0x80042000
CTRL_ADDR = 0x8004FF00
FLASH_SIZE = 0x01000000
SECTOR_SIZE = 4096
DEFAULT_CHUNK_SIZE = 0x8000

STATUS_NAMES = {
    0x00000000: "IDLE",
    0x42555359: "BUSY",
    0x444F4E45: "DONE",
    0x45524D47: "BAD_MAGIC",
    0x45525247: "RANGE_ERROR",
    0x45524944: "JEDEC_ID_ERROR",
    0x45525646: "VERIFY_ERROR",
}


def parse_int(value: str) -> int:
    return int(value, 0)


def run_openocd(config: Path, tcl: str, timeout_s: int) -> str:
    import tempfile

    with tempfile.NamedTemporaryFile("w", suffix=".tcl", delete=False) as handle:
        handle.write(tcl)
        tcl_path = Path(handle.name)
    try:
        cmd = ["openocd", "-f", str(config), "-f", str(tcl_path)]
        proc = subprocess.run(
            cmd,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=timeout_s,
            check=False,
        )
        if proc.returncode != 0:
            print(proc.stdout, file=sys.stderr)
            raise RuntimeError(f"OpenOCD failed with exit code {proc.returncode}")
        return proc.stdout
    finally:
        try:
            tcl_path.unlink()
        except FileNotFoundError:
            pass


def words_from_bytes(data: bytes) -> list[int]:
    padded = data + bytes((-len(data)) % 4)
    return [int.from_bytes(padded[idx : idx + 4], "little") for idx in range(0, len(padded), 4)]


def tcl_write_words(base_addr: int, words: list[int]) -> str:
    return "\n".join(
        f"m32_sba_write32 0x{base_addr + idx * 4:08x} 0x{word:08x}"
        for idx, word in enumerate(words)
    )


def common_tcl() -> str:
    return """
proc m32_wait_sba {} {
    for {set i 0} {$i < 100000} {incr i} {
        set sbcs [riscv dmi_read 0x38]
        if {($sbcs & 0x00200000) == 0} {
            if {($sbcs & 0x00407000) != 0} {
                error [format "SBA error, sbcs=0x%08x" $sbcs]
            }
            return
        }
    }
    error "timeout waiting for SBA"
}

proc m32_wait_abstract {} {
    for {set i 0} {$i < 100000} {incr i} {
        set abstractcs [riscv dmi_read 0x16]
        if {($abstractcs & 0x00001000) == 0} {
            if {($abstractcs & 0x00000700) != 0} {
                error [format "abstract command error, abstractcs=0x%08x" $abstractcs]
            }
            return
        }
    }
    error "timeout waiting for abstract command"
}

proc m32_wait_halted {} {
    for {set i 0} {$i < 100000} {incr i} {
        set dmstatus [riscv dmi_read 0x11]
        if {($dmstatus & 0x00000300) != 0} {
            return
        }
    }
    error "timeout waiting for halted hart"
}

proc m32_sba_write32 {addr value} {
    riscv dmi_write 0x39 $addr
    riscv dmi_write 0x3c $value
    m32_wait_sba
}

proc m32_sba_read32 {addr} {
    riscv dmi_write 0x39 $addr
    riscv dmi_read 0x3c
    m32_wait_sba
    set value [riscv dmi_read 0x3c]
    m32_wait_sba
    return $value
}

proc m32_halt {} {
    riscv dmi_write 0x10 0x80000001
    m32_wait_halted
}

proc m32_resume {} {
    riscv dmi_write 0x10 0x40000001
}

proc m32_write_dpc {addr} {
    riscv dmi_write 0x04 $addr
    riscv dmi_write 0x17 0x002307b1
    m32_wait_abstract
}

proc m32_write_csr {csr value} {
    riscv dmi_write 0x04 $value
    riscv dmi_write 0x17 [expr {0x00230000 | ($csr & 0xffff)}]
    m32_wait_abstract
}
"""


def build_chunk_tcl(
    programmer_words: list[int],
    payload_words: list[int],
    flash_offset: int,
    length: int,
    sleep_ms: int,
) -> str:
    return f"""
init
{common_tcl()}
m32_halt
m32_write_csr 0x300 0x00000000
m32_write_csr 0x304 0x00000000
{tcl_write_words(BRAM_BASE, programmer_words)}
{tcl_write_words(PAYLOAD_ADDR, payload_words)}
m32_sba_write32 0x{CTRL_ADDR + 0x00:08x} 0x{CTRL_MAGIC:08x}
m32_sba_write32 0x{CTRL_ADDR + 0x04:08x} 0x{flash_offset:08x}
m32_sba_write32 0x{CTRL_ADDR + 0x08:08x} 0x{length:08x}
m32_sba_write32 0x{CTRL_ADDR + 0x0c:08x} 0x{PAYLOAD_ADDR:08x}
m32_sba_write32 0x{CTRL_ADDR + 0x10:08x} 0x00000000
m32_sba_write32 0x{CTRL_ADDR + 0x14:08x} 0x00000000
m32_sba_write32 0x{CTRL_ADDR + 0x18:08x} 0x00000000
m32_sba_write32 0x{CTRL_ADDR + 0x1c:08x} 0x00000000
m32_write_dpc 0x{BRAM_BASE:08x}
m32_resume
sleep {sleep_ms}
m32_halt
set s0 [m32_sba_read32 0x{CTRL_ADDR + 0x10:08x}]
set s1 [m32_sba_read32 0x{CTRL_ADDR + 0x14:08x}]
set s2 [m32_sba_read32 0x{CTRL_ADDR + 0x18:08x}]
set s3 [m32_sba_read32 0x{CTRL_ADDR + 0x1c:08x}]
puts [format "M32_STATUS %08x %08x %08x %08x" $s0 $s1 $s2 $s3]
shutdown
"""


def chunk_sleep_ms(length: int) -> int:
    sectors = max(1, math.ceil(length / SECTOR_SIZE))
    pages = max(1, math.ceil(length / 256))
    return 1500 + sectors * 900 + pages * 50


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openocd-cfg", default="soc/scripts/openocd_hs2_m32_riscv.cfg")
    parser.add_argument("--programmer", required=True, type=Path)
    parser.add_argument("--bin", required=True, type=Path)
    parser.add_argument("--offset", required=True, type=parse_int)
    parser.add_argument("--chunk-size", type=parse_int, default=DEFAULT_CHUNK_SIZE)
    parser.add_argument("--timeout-scale", type=float, default=2.0)
    args = parser.parse_args()

    config = Path(args.openocd_cfg)
    image = args.bin.read_bytes()
    programmer = args.programmer.read_bytes()
    if not image:
        raise RuntimeError("input binary is empty")
    if args.offset < 0 or args.offset + len(image) > FLASH_SIZE:
        raise RuntimeError("requested write exceeds low 16 MiB flash/XIP window")
    if args.chunk_size <= 0 or args.chunk_size > (CTRL_ADDR - PAYLOAD_ADDR):
        raise RuntimeError("chunk size does not fit in the reserved BRAM payload window")
    if len(programmer) == 0 or len(programmer) > (PAYLOAD_ADDR - BRAM_BASE):
        raise RuntimeError("programmer binary does not fit in the reserved BRAM code window")

    print(
        f"Programming {len(image)} bytes at flash offset 0x{args.offset:06x} "
        f"in {args.chunk_size} byte chunks"
    )
    programmer_words = words_from_bytes(programmer)
    pos = 0
    while pos < len(image):
        chunk = image[pos : pos + args.chunk_size]
        flash_offset = args.offset + pos
        sleep_ms = chunk_sleep_ms(len(chunk))
        # Budget the OpenOCD timeout for the flash-erase/program sleep AND the
        # System Bus Access streaming of the programmer + payload, which over a
        # slow HS2 JTAG dominates the session for a full 32 KiB chunk (~tens of
        # seconds) and is not captured by sleep_ms. A generous floor keeps large
        # images (e.g. the FreeRTOS demo) from tripping the subprocess timeout.
        sba_ms = (len(programmer) + len(chunk)) // 4 * 8
        timeout_s = max(
            90,
            math.ceil(((sleep_ms + sba_ms) / 1000.0) * args.timeout_scale) + 10,
        )
        print(f"  chunk offset=0x{flash_offset:06x} size={len(chunk)} sleep={sleep_ms}ms")
        output = run_openocd(
            config,
            build_chunk_tcl(
                programmer_words,
                words_from_bytes(chunk),
                flash_offset,
                len(chunk),
                sleep_ms,
            ),
            timeout_s,
        )
        match = re.search(r"M32_STATUS\s+([0-9a-fA-F]{8})\s+([0-9a-fA-F]{8})\s+([0-9a-fA-F]{8})\s+([0-9a-fA-F]{8})", output)
        if not match:
            print(output, file=sys.stderr)
            raise RuntimeError("OpenOCD output did not contain M32_STATUS")
        status, error_offset, expected, actual = [int(group, 16) for group in match.groups()]
        if status != STATUS_DONE:
            name = STATUS_NAMES.get(status, f"0x{status:08x}")
            print(output, file=sys.stderr)
            raise RuntimeError(
                f"flash programmer failed: {name}, "
                f"error_offset=0x{error_offset:08x}, expected=0x{expected:08x}, actual=0x{actual:08x}"
            )
        pos += len(chunk)

    print("PASS: SPI flash programmed and verified")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
