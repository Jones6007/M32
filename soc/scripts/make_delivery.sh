#!/usr/bin/env bash
# M32 SoC delivery packager.
#
# Builds the bilingual PDF user manuals from soc/docs/manual/, assembles a
# source delivery from the current git HEAD (tracked files only), verifies the
# package contents, and produces m32-<version>.tar.bz2.
#
# Usage:
#   soc/scripts/make_delivery.sh [output-dir]      (default: <repo>/deliver)
#
# Copyright 2026 WiSilicon
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="${1:-$REPO_ROOT/deliver}"
MANUAL_DIR="$REPO_ROOT/soc/docs/manual"

CHROME="$(command -v google-chrome || command -v chromium || command -v chromium-browser || true)"
if [ -z "$CHROME" ]; then
    echo "ERROR: need google-chrome/chromium to render the PDF manuals" >&2
    exit 1
fi

cd "$REPO_ROOT"
GIT_SHA="$(git rev-parse --short HEAD)"
VERSION="$(date +%Y%m%d)-g${GIT_SHA}"
PKG="m32-${VERSION}"

if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "WARNING: working tree has uncommitted changes; the package is built from HEAD (${GIT_SHA})." >&2
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "== 1/5 Rendering PDF manuals"
mkdir -p "$STAGE/pdf"
for doc in m32_user_manual m32_datasheet; do
    for m in en zh_tw; do
        src="$MANUAL_DIR/${doc}_${m}.html"
        out="$STAGE/pdf/${doc}_${m}.pdf"
        [ -f "$src" ] || { echo "ERROR: missing $src" >&2; exit 1; }
        "$CHROME" --headless --disable-gpu --no-sandbox --print-to-pdf="$out" \
                  --no-pdf-header-footer "file://$src" >/dev/null 2>&1
        [ -s "$out" ] || { echo "ERROR: PDF render failed for $src" >&2; exit 1; }
    done
done

echo "== 2/5 Exporting sources from git HEAD"
mkdir -p "$STAGE/$PKG"
git archive --format=tar HEAD | tar -x -C "$STAGE/$PKG"
# Internal agent-workflow file is not part of the delivery.
rm -f "$STAGE/$PKG/AGENT.md"

mkdir -p "$STAGE/$PKG/docs-pdf"
cp "$STAGE/pdf/"*.pdf "$STAGE/$PKG/docs-pdf/"

{
    echo "M32 SoC delivery"
    echo "version:  $VERSION"
    echo "git:      $(git rev-parse HEAD)"
    echo "date:     $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "license:  Apache-2.0 (see LICENSE, NOTICE)"
} > "$STAGE/$PKG/VERSION.txt"

echo "== 3/5 Verifying package contents"
required=(
    LICENSE NOTICE README.md VERSION.txt
    docs-pdf/m32_user_manual_en.pdf
    docs-pdf/m32_user_manual_zh_tw.pdf
    docs-pdf/m32_datasheet_en.pdf
    docs-pdf/m32_datasheet_zh_tw.pdf
    soc/Makefile
    soc/rtl/core/m32_core.v
    soc/rtl/core/m32_ifetch_prefetch_buffer.v
    soc/rtl/debug/m32_debug_module_axi.v
    soc/rtl/debug/m32_jtag_dtm.v
    soc/rtl/top/m32_soc_axi_top.v
    soc/rtl/top/m32_pynq_z2_top.v
    soc/fpga/pynq_z2/build.tcl
    soc/fpga/pynq_z2/program.tcl
    soc/fpga/pynq_z2/pynq_z2.xdc
    soc/scripts/m32_flash_program.py
    soc/scripts/m32_make_flash_image.py
    soc/scripts/openocd_hs2_m32_riscv.cfg
    soc/docs/memory_map.md
    soc/docs/manual/m32_user_manual_en.html
    soc/docs/manual/m32_user_manual_zh_tw.html
    sw/sdk/mk/m32_sdk.mk
    sw/sdk/startup/crt0.S
    sw/sdk/freertos/kernel/tasks.c
    sw/sdk/app/coremark/coremark/core_main.c
    sw/sdk/app/freertos_demo/Makefile
    sw/sdk/app/hello_sdk/Makefile
    sw/firmware/m32_crc_flash_boot.c
)
missing=0
for f in "${required[@]}"; do
    if [ ! -e "$STAGE/$PKG/$f" ]; then
        echo "MISSING: $f" >&2
        missing=1
    fi
done
[ "$missing" -eq 0 ] || { echo "ERROR: package verification failed" >&2; exit 1; }
if find "$STAGE/$PKG" -name '__pycache__' -o -name '*.pyc' -o -name 'build' -type d | grep -q .; then
    echo "ERROR: build artifacts leaked into the package" >&2
    exit 1
fi

echo "== 4/5 Writing manifest"
( cd "$STAGE/$PKG" && find . -type f | sort | sed 's|^\./||' \
    | xargs sha256sum > "$STAGE/MANIFEST.sha256" )
mv "$STAGE/MANIFEST.sha256" "$STAGE/$PKG/MANIFEST.sha256"

echo "== 5/5 Creating archive"
mkdir -p "$OUT_DIR"
TARBALL="$OUT_DIR/$PKG.tar.bz2"
tar -cjf "$TARBALL" -C "$STAGE" "$PKG"

echo
echo "Delivery: $TARBALL"
echo "sha256:   $(sha256sum "$TARBALL" | cut -d' ' -f1)"
echo "files:    $(tar -tjf "$TARBALL" | grep -vc '/$')"
