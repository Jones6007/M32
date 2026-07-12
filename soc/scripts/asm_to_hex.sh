#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "usage: $0 input.S output.hex" >&2
    exit 2
fi

src="$1"
out="$2"
tmp_base="$(mktemp -d /tmp/m32_asm_to_hex.XXXXXX)"
trap 'rm -rf "$tmp_base"' EXIT

obj="$tmp_base/test.o"
elf="$tmp_base/test.elf"
bin="$tmp_base/test.bin"
raw="$tmp_base/raw.hex"
hex_words="${HEX_WORDS:-4096}"

riscv-none-elf-gcc -x assembler-with-cpp -march=rv32im_zicsr_zifencei -mabi=ilp32 \
    -nostdlib -nostartfiles -Wl,-Ttext=0x80000000 -Wl,--no-relax \
    -o "$elf" "$src"
riscv-none-elf-objcopy -O binary -j .text "$elf" "$bin"
od -An -tx4 -w4 "$bin" | awk '{print $1}' > "$raw"

mkdir -p "$(dirname "$out")"
awk -v hex_words="$hex_words" '
    { print; count += 1 }
    END {
        while (count < hex_words) {
            print "00000013";
            count += 1;
        }
        if (count > hex_words) {
            exit 1;
        }
    }
' "$raw" > "$out"
