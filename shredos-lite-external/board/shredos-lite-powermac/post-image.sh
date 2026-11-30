#!/bin/sh
# Apple PowerMac (New World: Blue & White G3 and later, G4, G5): build an
# ISO with an Apple Partition Map and an HFS+ view, as grub-mkrescue does
# for powerpc-ieee1275:
#  - Apple Open Firmware boots the "blessed" folder
#    /System/Library/CoreServices: it runs the file of type "tbxi" there
#    (BootX = GRUB's grub.chrp script), which loads GRUB's grub.elf.
#    Hold C at the chime to boot the CD; a USB stick needs an Open
#    Firmware "boot" command (see BUILDING.md).
#  - CHRP-style firmware can use /ppc/bootinfo.txt instead.
# The root filesystem is an initramfs inside vmlinux, so nothing else is
# read from the media after the kernel is loaded.
#   usage (BR2_ROOTFS_POST_SCRIPT_ARGS): <target-name>, e.g. powermac-g3g4
set -e

BOARD_DIR="$(dirname "$0")"
NAME="${2:-powermac}"
GRUB_DIR="$BINARIES_DIR/grub-powerpc-ieee1275"
ISO_ROOT="$BINARIES_DIR/iso-root"
CORE="$BINARIES_DIR/grub-core.elf"
ISO="$BINARIES_DIR/disk.iso"
CS="$ISO_ROOT/System/Library/CoreServices"

[ -d "$GRUB_DIR" ] || { echo "post-image: $GRUB_DIR missing (BR2_PACKAGE_GRUB2_IEEE1275)" >&2; exit 1; }
[ -f "$BINARIES_DIR/vmlinux" ] || { echo "post-image: vmlinux missing" >&2; exit 1; }

rm -rf "$ISO_ROOT" "$CORE" "$ISO"
mkdir -p "$ISO_ROOT/boot/grub/powerpc-ieee1275" "$ISO_ROOT/ppc" "$CS"

# grub-embedded.cfg is built into the core image and finds the media by a
# marker file, whichever device Open Firmware booted from.
"$HOST_DIR/bin/grub-mkimage" \
	-d "$GRUB_DIR" \
	-O powerpc-ieee1275 \
	-p /boot/grub \
	-c "$BOARD_DIR/grub-embedded.cfg" \
	-o "$CORE" \
	part_apple part_msdos part_gpt iso9660 hfsplus hfs fat ext2 \
	search search_fs_file configfile normal linux boot echo test ls

cp "$GRUB_DIR"/*.mod "$GRUB_DIR"/*.lst "$ISO_ROOT/boot/grub/powerpc-ieee1275/"
cp "$CORE" "$ISO_ROOT/boot/grub/powerpc.elf"
cp "$CORE" "$CS/grub.elf"
cp "$GRUB_DIR/grub.chrp" "$CS/BootX"
cp "$BOARD_DIR/grub.cfg" "$ISO_ROOT/boot/grub/grub.cfg"
: > "$ISO_ROOT/boot/grub/shredos-lite-powermac.id"
cp "$BOARD_DIR/bootinfo.txt" "$ISO_ROOT/ppc/bootinfo.txt"
cp "$BINARIES_DIR/vmlinux" "$ISO_ROOT/boot/vmlinux"

"$HOST_DIR/bin/xorriso" -as mkisofs \
	-o "$ISO" \
	-R -J \
	-V SHREDOS_PMAC \
	-sysid PPC \
	-hfsplus \
	-apm-block-size 2048 \
	-hfsplus-file-creator-type chrp tbxi /System/Library/CoreServices/BootX \
	-hfs-bless-by p /System/Library/CoreServices \
	"$ISO_ROOT"

rm -rf "$ISO_ROOT"
sh "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/common/finalize-artifacts.sh" "$NAME" disk.iso
