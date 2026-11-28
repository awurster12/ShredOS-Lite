#!/bin/sh
# x86_64 EFI: the root filesystem is an initramfs built into bzImage, so the
# disk image only needs the EFI system partition (GRUB + bzImage).
set -e

support/scripts/genimage.sh -c "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/shredos-lite/genimage-efi.cfg"
sh "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/common/finalize-artifacts.sh" x86_64-efi disk.img
