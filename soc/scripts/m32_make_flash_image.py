#!/usr/bin/env python3
"""Create an M32 SPI flash boot image from a Dhrystone ELF."""

from __future__ import annotations

import argparse
import re
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path


MAGIC = 0x4459324D
VERSION = 3
ITCM_BASE = 0x80010000
ITCM_LIMIT = 0x80014000
DTCM_BASE = 0x80020000
DTCM_LIMIT = 0x80024000
BRAM_BASE = 0x80042000
BRAM_LIMIT = 0x80050000
HEADER_SIZE = 32
SEGMENT_SIZE = 16
SEGMENT_FLAG_ZERO = 1


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True)


def parse_sections(elf: Path) -> dict[str, tuple[int, int]]:
    output = run(["riscv-none-elf-objdump", "-h", str(elf)])
    sections: dict[str, tuple[int, int]] = {}
    pattern = re.compile(r"^\s*\d+\s+(\S+)\s+([0-9a-fA-F]+)\s+([0-9a-fA-F]+)\s+")
    for line in output.splitlines():
        match = pattern.match(line)
        if match:
            name = match.group(1)
            size = int(match.group(2), 16)
            vma = int(match.group(3), 16)
            sections[name] = (vma, size)
    return sections


def symbol_value(elf: Path, name: str) -> int:
    output = run(["riscv-none-elf-nm", "-n", str(elf)])
    pattern = re.compile(rf"^([0-9a-fA-F]+)\s+\S\s+{re.escape(name)}$")
    for line in output.splitlines():
        match = pattern.match(line)
        if match:
            return int(match.group(1), 16)
    raise RuntimeError(f"missing symbol: {name}")


def entry_point(elf: Path) -> int:
    output = run(["riscv-none-elf-readelf", "-h", str(elf)])
    pattern = re.compile(r"Entry point address:\s+0x([0-9a-fA-F]+)")
    for line in output.splitlines():
        match = pattern.search(line)
        if match:
            return int(match.group(1), 16)
    raise RuntimeError("missing ELF entry point")


def dump_section(elf: Path, section: str, out: Path) -> bytes:
    subprocess.check_call(["riscv-none-elf-objcopy", f"--dump-section", f"{section}={out}", str(elf)])
    return out.read_bytes()


def collect_range(elf: Path, sections: dict[str, tuple[int, int]], names: list[str]) -> tuple[int, bytes]:
    present = [(name, sections[name][0], sections[name][1]) for name in names if name in sections and sections[name][1] != 0]
    if not present:
        return 0, b""
    start = min(addr for _, addr, _ in present)
    end = max(addr + size for _, addr, size in present)
    image = bytearray(end - start)
    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        for name, addr, size in present:
            data = dump_section(elf, name, tmp / f"{name.strip('.')}.bin")
            if len(data) != size:
                raise RuntimeError(f"section {name} dump size mismatch")
            image[addr - start : addr - start + size] = data
    return start, bytes(image)


def align4(data: bytes) -> bytes:
    return data + bytes((-len(data)) % 4)


def parse_section_list(value: str) -> list[str]:
    return [name.strip() for name in value.split(",") if name.strip()]


def check_region(dst: int, size: int, desc: str) -> None:
    if size == 0:
        return
    ranges = [
        ("ITCM", ITCM_BASE, ITCM_LIMIT),
        ("DTCM", DTCM_BASE, DTCM_LIMIT),
        ("BRAM", BRAM_BASE, BRAM_LIMIT),
    ]
    for _, base, limit in ranges:
        if dst >= base and dst + size <= limit:
            return
    formatted = ", ".join(f"{name}=0x{base:08x}..0x{limit:08x}" for name, base, limit in ranges)
    raise RuntimeError(f"{desc} range 0x{dst:08x}..0x{dst + size:08x} is outside supported memory ({formatted})")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--copy-sections",
        action="append",
        default=[],
        metavar="SECTION[,SECTION...]",
        help="add one initialized load segment from the listed ELF sections",
    )
    parser.add_argument(
        "--zero-section",
        action="append",
        default=[],
        metavar="SECTION",
        help="add one zero-fill segment from an ELF section such as .bss",
    )
    parser.add_argument(
        "--no-crc",
        action="store_true",
        help="write a deliberately incorrect v3 CRC for negative testing",
    )
    parser.add_argument("elf", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()

    sections = parse_sections(args.elf)
    copy_groups = [parse_section_list(group) for group in args.copy_sections]
    if not copy_groups:
        copy_groups = [[".text"], [".rodata", ".srodata", ".data", ".sdata"]]
    zero_sections = args.zero_section if args.zero_section else [".bss"]
    entry = entry_point(args.elf)
    stack_top = symbol_value(args.elf, "__stack_top")

    copy_segments: list[tuple[int, bytes, int, str]] = []
    for group in copy_groups:
        dst, data = collect_range(args.elf, sections, group)
        if not data:
            continue
        desc = ",".join(group)
        check_region(dst, len(data), desc)
        copy_segments.append((dst, data, 0, desc))

    zero_segments: list[tuple[int, bytes, int, str]] = []
    for name in zero_sections:
        dst, size = sections.get(name, (0, 0))
        if size == 0:
            continue
        check_region(dst, size, name)
        zero_segments.append((dst, bytes(size), SEGMENT_FLAG_ZERO, name))

    segments = copy_segments + zero_segments
    if not segments:
        raise RuntimeError("image has no load segments")

    payload_off = align4(bytes(HEADER_SIZE + (len(segments) * SEGMENT_SIZE)))
    flash_off = len(payload_off)
    table = bytearray()
    payload = bytearray()
    for dst, data, flags, _ in segments:
        if flags & SEGMENT_FLAG_ZERO:
            table += struct.pack("<4I", dst, len(data), 0, flags)
            continue
        table += struct.pack("<4I", dst, len(data), flash_off, flags)
        aligned = align4(data)
        payload += aligned
        flash_off += len(aligned)

    header = struct.pack("<8I", MAGIC, VERSION, entry, stack_top, len(segments), 0, 0, 0)
    image = bytearray(header + table + bytes(len(payload_off) - HEADER_SIZE - len(table)) + payload)
    payload_len = len(image)
    struct.pack_into("<I", image, 0x18, payload_len)
    crc32 = zlib.crc32(image) & 0xffffffff
    stored_crc32 = crc32 ^ 0xffffffff if args.no_crc else crc32
    struct.pack_into("<I", image, 0x14, stored_crc32)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(image)
    if args.no_crc:
        print(f"NOTE: --no-crc requested; stored deliberately wrong crc32=0x{stored_crc32:08x}")
    print(
        f"Wrote {args.out}: entry 0x{entry:08x}, stack 0x{stack_top:08x}, "
        f"{len(segments)} segments, crc32=0x{stored_crc32:08x}, payload_len={payload_len}"
    )
    for dst, data, flags, desc in segments:
        action = "zero" if (flags & SEGMENT_FLAG_ZERO) else "copy"
        print(f"  {action:4s} {desc}: {len(data)} bytes -> 0x{dst:08x}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
