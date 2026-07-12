#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 3 ]; then
    echo "usage: $0 input.elf output.hex section..." >&2
    exit 2
fi

elf="$1"
out="$2"
shift 2

tmp_base="$(mktemp -d /tmp/m32_elf_section_to_hex.XXXXXX)"
trap 'rm -rf "$tmp_base"' EXIT

bin="$tmp_base/section.bin"
raw="$tmp_base/raw.hex"
hex_words="${HEX_WORDS:-2048}"
objcopy_args=(-O binary)

for section in "$@"; do
    objcopy_args+=(-j "$section")
done

riscv-none-elf-objcopy "${objcopy_args[@]}" "$elf" "$bin"
od -An -tx4 -w4 -v "$bin" | awk '{print $1}' > "$raw"

mkdir -p "$(dirname "$out")"
awk -v hex_words="$hex_words" '
    BEGIN { count = 0 }
    { lines[count] = $1; count += 1 }
    END {
        if (count > hex_words) {
            print "section image exceeds HEX_WORDS=" hex_words > "/dev/stderr";
            exit 1;
        }
        for (idx = 0; idx < count; idx += 1) {
            print lines[idx];
        }
        while (count < hex_words) {
            print "00000000";
            count += 1;
        }
    }
' "$raw" > "$out"
