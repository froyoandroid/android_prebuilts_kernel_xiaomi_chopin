#!/bin/bash
# Copy the 6.12 base DTB and pack the chopin dtbo.img into this directory,
# then run the post-build checks. Written 2026-12-05 by Hark, NOT run yet
# (no 6.12 build exists; frye's no-build rule 2026-12-02). Packaging step as
# in xiaomi-klee-devs klee extract-files.sh ("Generating DTB & DTBO images").
#
# Usage: pack-dtb.sh <mtk dist dir>
#   e.g. out/dist/kernel_device_modules-6.12/mgk_64_k612.user  (UNVERIFIED path)
# Needs: mkdtimg (prebuilts/kernel-build-tools/linux-x86/bin), fdtoverlay,
#        fdtget, python3.
set -euo pipefail

DIST="${1:?usage: $0 <mgk_64_k612.user dist dir>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="${ROOT_DIR:-$PWD}"
MKDTIMG="${MKDTIMG:-${ROOT_DIR}/prebuilts/kernel-build-tools/linux-x86/bin/mkdtimg}"
[ -x "$MKDTIMG" ] || MKDTIMG="$(command -v mkdtimg)"
LIMIT=524288   # stock LK DTB_MAX_SIZE: base + selected dtbo entry

pick() { # dist keeps the "mediatek/" path (copy_to_dist_dir flat = False)
    if [ -f "$DIST/mediatek/$1" ]; then echo "$DIST/mediatek/$1";
    elif [ -f "$DIST/$1" ]; then echo "$DIST/$1";
    else echo "missing $1 in $DIST" >&2; exit 1; fi
}
BASE="$(pick mt6893.dtb)"
OVL="$(pick mt6893-chopin-overlay.dtbo)"

# AOSP cats every *.dtb in BOARD_PREBUILT_DTBIMAGE_DIR into vendor_boot:
# exactly one .dtb may live here.
for f in "$HERE"/*.dtb; do
    [ -e "$f" ] || continue
    [ "$(basename "$f")" = mt6893.dtb ] || { echo "stray $f: remove it" >&2; exit 1; }
done

cp "$BASE" "$HERE/mt6893.dtb"
# One entry, id 0, page 2048: same layout as the stock dtbo.img.
# Equivalent: mkdtimg cfg_create dtbo.img <kdm>/arch/arm64/boot/dts/dtbo.cfg --dtb-dir <dir of overlay>
"$MKDTIMG" create "$HERE/dtbo.img" --page_size=2048 "$OVL" --id=0

# 1. FDT magic d00dfeed on the base and on the overlay
for f in "$HERE/mt6893.dtb" "$OVL"; do
    [ "$(head -c4 "$f" | od -An -tx1 | tr -d ' \n')" = d00dfeed ] || { echo "bad FDT magic: $f" >&2; exit 1; }
done
# 2. __symbols__ in the base (needs DTC_FLAGS -@)
fdtget -l "$HERE/mt6893.dtb" /__symbols__ >/dev/null 2>&1 || \
    fdtget -p "$HERE/mt6893.dtb" /__symbols__ >/dev/null || { echo "no __symbols__ in mt6893.dtb" >&2; exit 1; }
# 3. dry overlay apply: catches labels missing in the base before LK does
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fdtoverlay -i "$HERE/mt6893.dtb" -o "$TMP/merged.dtb" "$OVL"
# 4. DT table header + size budget (base + the one dtbo entry <= 512 KiB)
python3 - "$HERE/dtbo.img" "$HERE/mt6893.dtb" "$LIMIT" <<'PY'
import struct, sys
img, base, limit = sys.argv[1], sys.argv[2], int(sys.argv[3])
d = open(img, 'rb').read()
magic, total, hsz, esz, n, eoff, page, ver = struct.unpack('>8I', d[:32])
assert magic == 0xd7b7ab1e, hex(magic)
assert (n, page, ver) == (1, 2048, 0), (n, page, ver)
dsz, doff, eid, rev = struct.unpack('>4I', d[eoff:eoff + 16])
assert eid == 0 and rev == 0, (eid, rev)
assert d[doff:doff + 4] == b'\xd0\x0d\xfe\xed'
bsz = len(open(base, 'rb').read())
print(f"base {bsz} + dtbo entry {dsz} = {bsz + dsz} (limit {limit})")
assert bsz + dsz <= limit
PY
echo "OK: $HERE/mt6893.dtb $HERE/dtbo.img"
echo "Still to check after the ROM build: unpack_bootimg on vendor_boot, dtb magic d00dfeed."
