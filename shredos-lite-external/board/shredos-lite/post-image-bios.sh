#!/bin/sh
# x86_64 BIOS: MBR + GRUB core image + FAT boot partition (bzImage with the
# initramfs root filesystem built in, so the system runs from RAM).
set -e

# GRUB's 512-byte MBR boot code. It is not installed to the target (that would
# put all of GRUB's tools into the RAM root filesystem), so take it from the
# grub2 build directory.
set -- "$BUILD_DIR"/grub2-*/build-i386-pc/grub-core/boot.img
[ "$#" -eq 1 ] && [ -f "$1" ] || { echo "post-image-bios: expected one grub boot.img, found: $*" >&2; exit 1; }
cp -f "$1" "$BINARIES_DIR/boot.img"

support/scripts/genimage.sh -c "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/shredos-lite/genimage-bios.cfg"
sh "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/common/finalize-artifacts.sh" x86_64-bios disk.img
