#!/bin/sh
# ppc64le (IBM Power): build a hybrid ISO that boots
#  - as a CD/DVD or PowerVM virtual optical device (VIOS media repository):
#    Open Firmware reads /ppc/bootinfo.txt and loads GRUB from
#    /boot/grub/powerpc.elf (CHRP boot, as grub-mkrescue does);
#  - written raw to a USB stick or disk: the MBR has a PReP boot partition
#    (type 0x41) holding the same GRUB ELF, which PowerVM/SLOF firmware
#    loads; Petitboot on bare-metal OpenPOWER instead reads
#    /boot/grub/grub.cfg from the ISO 9660 filesystem and kexecs vmlinux.
# The root filesystem is an initramfs inside vmlinux, so nothing else is
# read from the media after the kernel is loaded.
set -e

BOARD_DIR="$(dirname "$0")"
GRUB_DIR="$BINARIES_DIR/grub-powerpc-ieee1275"
ISO_ROOT="$BINARIES_DIR/iso-root"
CORE="$BINARIES_DIR/grub-core.elf"
ISO="$BINARIES_DIR/disk.iso"

[ -d "$GRUB_DIR" ] || { echo "post-image: $GRUB_DIR missing (BR2_PACKAGE_GRUB2_IEEE1275)" >&2; exit 1; }
[ -f "$BINARIES_DIR/vmlinux" ] || { echo "post-image: vmlinux missing" >&2; exit 1; }

rm -rf "$ISO_ROOT" "$CORE" "$ISO"
mkdir -p "$ISO_ROOT/boot/grub" "$ISO_ROOT/ppc"

# grub-embedded.cfg is built into the core image. Firmware may load GRUB
# from the PReP partition or from the ISO 9660 tree, so it finds the media
# by a marker file rather than by a fixed device name. (GRUB's embedded
# config does not accept comment lines, so they live here.)
# Everything needed to reach grub.cfg is built into the core image; the
# module directory is copied too so other GRUB commands remain usable.
"$HOST_DIR/bin/grub-mkimage" \
	-d "$GRUB_DIR" \
	-O powerpc-ieee1275 \
	-p /boot/grub \
	-c "$BOARD_DIR/grub-embedded.cfg" \
	-o "$CORE" \
	part_msdos part_gpt part_apple iso9660 fat ext2 \
	search search_fs_file configfile normal linux boot echo test ls

mkdir -p "$ISO_ROOT/boot/grub/powerpc-ieee1275"
cp "$GRUB_DIR"/*.mod "$GRUB_DIR"/*.lst "$ISO_ROOT/boot/grub/powerpc-ieee1275/"
cp "$CORE" "$ISO_ROOT/boot/grub/powerpc.elf"
cp "$BOARD_DIR/grub.cfg" "$ISO_ROOT/boot/grub/grub.cfg"
: > "$ISO_ROOT/boot/grub/shredos-lite-ppc64le.id"
cp "$BOARD_DIR/bootinfo.txt" "$ISO_ROOT/ppc/bootinfo.txt"
cp "$BINARIES_DIR/vmlinux" "$ISO_ROOT/boot/vmlinux"

"$HOST_DIR/bin/xorriso" -as mkisofs \
	-o "$ISO" \
	-R -J \
	-V SHREDOS_PPC64LE \
	-sysid PPC \
	-prep-boot-part "$CORE" \
	"$ISO_ROOT"

rm -rf "$ISO_ROOT"
sh "${BR2_EXTERNAL_SHREDOS_LITE_PATH}/board/common/finalize-artifacts.sh" ppc64le disk.iso
