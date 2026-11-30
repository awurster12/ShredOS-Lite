#!/bin/sh
# Collect the final, flashable image for one target into a single,
# uniquely named location: $BINARIES_DIR/release/
#   usage: finalize-artifacts.sh <target-name> <image-file-in-BINARIES_DIR>
set -e

NAME="$1"
IMG="${2:-disk.img}"
REL="$BINARIES_DIR/release"

[ -n "$NAME" ] || { echo "finalize-artifacts: missing target name" >&2; exit 1; }
[ -f "$BINARIES_DIR/$IMG" ] || { echo "finalize-artifacts: $BINARIES_DIR/$IMG not found" >&2; exit 1; }

NWIPE_VER=$(sed -n 's/^NWIPE_VERSION *= *//p' "$BR2_EXTERNAL_SHREDOS_LITE_PATH/package/nwipe/nwipe.mk")
# Keep the input's extension: .img (disk images) or .iso (ppc64le hybrid ISO).
EXT="${IMG##*.}"
OUT="ShredOS-Lite-${NAME}-nwipe-${NWIPE_VER:-unknown}.${EXT}"

rm -rf "$REL"
mkdir -p "$REL"
# Hard link (falls back to copy) so no extra disk space is used.
ln -f "$BINARIES_DIR/$IMG" "$REL/$OUT" 2>/dev/null || cp -f "$BINARIES_DIR/$IMG" "$REL/$OUT"
( cd "$REL" && sha256sum "$OUT" > SHA256SUMS )
echo "finalize-artifacts: $REL/$OUT"
