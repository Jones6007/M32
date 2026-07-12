#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "usage: $0 input.elf output.hex" >&2
    exit 2
fi

elf="$1"
out="$2"
tmp_base="$(mktemp -d /tmp/m32_elf_to_hex.XXXXXX)"
trap 'rm -rf "$tmp_base"' EXIT

bin="$tmp_base/image.bin"
raw="$tmp_base/raw.hex"
hex_words="${HEX_WORDS:-65536}"

riscv-none-elf-objcopy -O binary "$elf" "$bin"
od -An -tx4 -w4 -v "$bin" | awk '{print $1}' > "$raw"

mkdir -p "$(dirname "$out")"
awk -v hex_words="$hex_words" '
    BEGIN { count = 0 }
    { lines[count] = $1; count += 1 }
    END {
        if (count > hex_words) {
            print "image exceeds HEX_WORDS=" hex_words > "/dev/stderr";
            exit 1;
        }
        for (idx = 0; idx < count; idx += 1) {
            print lines[idx];
        }
    }
' "$raw" > "$out"
