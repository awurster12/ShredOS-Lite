#!/bin/sh

set -e

BOARD_DIR=$(dirname "$0")

# Detect boot strategy, EFI or BIOS
if [ -d "$BINARIES_DIR/efi-part/" ]; then
    cp -f "$BOARD_DIR/grub-efi.cfg" "$BINARIES_DIR/efi-part/EFI/BOOT/grub.cfg"
else
    # BIOS: the root filesystem is an initramfs inside bzImage (runs from
    # RAM). grub.cfg and bzImage go on a small FAT boot partition that
    # genimage-bios.cfg builds; nothing else is read from the stick.
    cp -f "$BOARD_DIR/grub-bios.cfg" "$BINARIES_DIR/grub-bios.cfg"
    # GRUB's default grub.cfg is not needed inside the RAM root filesystem.
    rm -rf "$TARGET_DIR/boot/grub"
fi
