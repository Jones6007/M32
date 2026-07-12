#!/usr/bin/env python3
"""Check that the shared C CRC-32 helper matches Python zlib.crc32."""

from __future__ import annotations

import shutil
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[2]
INCLUDE_DIR = PROJECT_ROOT / "sw" / "include"


C_SOURCE = r"""
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "m32_crc32.h"

static int read_file(const char *path, uint8_t **data, uint32_t *len)
{
    FILE *fp = fopen(path, "rb");
    long size;
    uint8_t *buf;

    if (fp == NULL) {
        return 1;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return 1;
    }
    size = ftell(fp);
    if (size < 0) {
        fclose(fp);
        return 1;
    }
    if (fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        return 1;
    }
    buf = (uint8_t *)malloc((size_t)size + 1u);
    if (buf == NULL) {
        fclose(fp);
        return 1;
    }
    if (fread(buf, 1u, (size_t)size, fp) != (size_t)size) {
        free(buf);
        fclose(fp);
        return 1;
    }
    fclose(fp);
    *data = buf;
    *len = (uint32_t)size;
    return 0;
}

int main(int argc, char **argv)
{
    uint8_t *data;
    uint32_t len;
    uint32_t crc;

    if (argc != 3) {
        return 2;
    }
    if (read_file(argv[2], &data, &len) != 0) {
        return 2;
    }

    if (strcmp(argv[1], "bytes") == 0) {
        crc = m32_crc32(data, len);
    } else if (strcmp(argv[1], "wordzero5") == 0) {
        uint32_t off;
        crc = M32_CRC32_INIT;
        if ((len & 3u) != 0u) {
            free(data);
            return 2;
        }
        for (off = 0u; off < len; off += 4u) {
            uint32_t word = ((uint32_t)data[off + 0u]) |
                ((uint32_t)data[off + 1u] << 8) |
                ((uint32_t)data[off + 2u] << 16) |
                ((uint32_t)data[off + 3u] << 24);
            if (off == 0x14u) {
                word = 0u;
            }
            crc = m32_crc32_update_word_le(crc, word);
        }
        crc ^= M32_CRC32_FINAL_XOR;
    } else {
        free(data);
        return 2;
    }

    printf("%08x\n", crc);
    free(data);
    return 0;
}
"""


def find_cc() -> str | None:
    for name in ("cc", "gcc", "clang"):
        path = shutil.which(name)
        if path is not None:
            return path
    return None


def run_crc(exe: Path, mode: str, data: bytes, tmp: Path) -> int:
    input_path = tmp / f"{mode}.bin"
    input_path.write_bytes(data)
    output = subprocess.check_output([str(exe), mode, str(input_path)], text=True).strip()
    return int(output, 16)


def deterministic_bytes(length: int) -> bytes:
    return bytes(((idx * 37) + (idx >> 1) + 0x5a) & 0xff for idx in range(length))


def main() -> int:
    cc = find_cc()
    if cc is None:
        print("SKIP: no host C compiler found")
        return 0

    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        source = tmp / "crc32_host.c"
        exe = tmp / "crc32_host"
        source.write_text(C_SOURCE)
        subprocess.check_call(
            [cc, "-std=c99", "-Wall", "-Wextra", "-I", str(INCLUDE_DIR), str(source), "-o", str(exe)]
        )

        for length in (0, 1, 3, 4, 31, 64, 257, 1024):
            data = deterministic_bytes(length)
            got = run_crc(exe, "bytes", data, tmp)
            want = zlib.crc32(data) & 0xffffffff
            if got != want:
                print(f"FAIL: byte CRC length={length}: C=0x{got:08x} zlib=0x{want:08x}")
                return 1

        image = bytearray(deterministic_bytes(84))
        struct.pack_into("<I", image, 0x14, 0x12345678)
        zeroed = bytearray(image)
        zeroed[0x14:0x18] = b"\x00\x00\x00\x00"
        got = run_crc(exe, "wordzero5", bytes(image), tmp)
        want = zlib.crc32(zeroed) & 0xffffffff
        if got != want:
            print(f"FAIL: word[5]-zero CRC: C=0x{got:08x} zlib=0x{want:08x}")
            return 1

    print("PASS: host C CRC matches zlib, including word[5]-zeroed image convention")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
