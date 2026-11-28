#!/bin/sh
# AArch64 EFI: the root filesystem is an initramfs built into Image, so the
# disk image only needs the EFI system partition (GRUB + Image).
set -e

support/scripts/genimage.sh -c "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/shredos-lite-aarch64/genimage-efi.cfg"
sh "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/common/finalize-artifacts.sh" aarch64-efi disk.img
