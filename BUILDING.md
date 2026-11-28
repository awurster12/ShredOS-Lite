# Building ShredOS-Lite

This document covers building **ShredOS-Lite** with the current Buildroot-based workflow on both **Debian/Ubuntu** and **Arch Linux**.

The current recommended base is **Buildroot 2026.08.2** (latest stable release; it ships `libnvme` 1.16.2). ShredOS-Lite packages **nwipe v0.43** (which adds NVMe/SATA hardware sanitize and therefore requires `libnvme`).

> **Target compiler note:** Buildroot 2026.08.2 defaults to GCC 15, which compiles C as C23. The
> pinned Linux 6.1.24 kernel does not build with it (`cannot use keyword 'false' as enumeration
> constant`). The x86_64 (BIOS/UEFI) and AArch64 defconfigs therefore set `BR2_GCC_VERSION_14_X=y`
> (GCC 14.4.0). The Raspberry Pi 4 defconfig uses an external Bootlin toolchain and kernel 6.12, so it
> is unaffected. This only concerns the cross-compiler Buildroot builds; your host compiler does not matter.

## Overview

ShredOS-Lite is built using:

- a clean upstream Buildroot checkout
- a `br2-external` tree containing the ShredOS-Lite board files, configs, and custom package definitions

This keeps the project-specific files separate from upstream Buildroot and makes future upgrades much easier.

## Directory Layout

A typical working layout looks like this:

```text
~/src/
├── buildroot-2026.08.2/
└── shredos-lite-external/
```

The external tree should contain at least:

```text
shredos-lite-external/
├── Config.in
├── external.desc
├── external.mk
├── board/
│   ├── common/                (finalize-artifacts.sh, linux-arm64-nwipe.fragment, busybox-no-network.fragment)
│   ├── shredos-lite/          (x86_64: linux.config, GRUB, genimage)
│   ├── shredos-lite-aarch64/
│   └── shredos-lite-rpi4-64/
├── configs/
│   ├── pc_x86_64_bios_defconfig
│   ├── pc_x86_64_efi_defconfig
│   ├── pc_aarch64_efi_defconfig
│   └── raspberrypi4_64_nwipe_defconfig
└── package/
    └── nwipe/
```

## 1. Get Buildroot

Download the current stable Buildroot release:

```bash
cd ~/src
git clone --branch 2026.08.2 --depth 1 https://gitlab.com/buildroot.org/buildroot.git buildroot-2026.08.2
```

## 2. Debian / Ubuntu Build Dependencies

Install the required host packages:

```bash
sudo apt update
sudo apt install -y \
  build-essential git libncurses-dev wget curl python3 \
  bison flex unzip rsync xz-utils file bc cpio perl patch tar
```

## 3. Arch Linux Build Dependencies

Install the required host packages:

```bash
sudo pacman -S --needed \
  base-devel git ncurses wget curl python bison flex unzip \
  rsync xz file bc cpio perl patch tar
```

## 4. Build Commands

Run all build commands from the Buildroot tree:

```bash
cd ~/src/buildroot-2026.08.2
```

Each target is built in its **own output directory** (`O=output/<target>`), so
x86_64 BIOS, x86_64 UEFI, AArch64 and Raspberry Pi 4 builds never overwrite each
other and can be rebuilt independently.

### x86_64 UEFI build

```bash
make O=output/x86_64-efi BR2_EXTERNAL=../shredos-lite-external pc_x86_64_efi_defconfig
make O=output/x86_64-efi olddefconfig
make O=output/x86_64-efi
```

### x86_64 BIOS build

```bash
make O=output/x86_64-bios BR2_EXTERNAL=../shredos-lite-external pc_x86_64_bios_defconfig
make O=output/x86_64-bios olddefconfig
make O=output/x86_64-bios
```

### AArch64 (generic UEFI) build

```bash
make O=output/aarch64-efi BR2_EXTERNAL=../shredos-lite-external pc_aarch64_efi_defconfig
make O=output/aarch64-efi olddefconfig
make O=output/aarch64-efi
```

### Raspberry Pi 4 (64-bit) build

```bash
make O=output/rpi4-64 BR2_EXTERNAL=../shredos-lite-external raspberrypi4_64_nwipe_defconfig
make O=output/rpi4-64 olddefconfig
make O=output/rpi4-64
```

`BR2_EXTERNAL` only needs to be given once per output directory; it is remembered there.
To share downloaded sources between targets, export `BR2_DL_DIR=~/src/dl` before building.

### What is (and is not) in the image

ShredOS-Lite only carries what is needed to run nwipe and to save wipe
receipts to a USB stick:

- **Runs from RAM on every target.** All four defconfigs use
  `BR2_TARGET_ROOTFS_INITRAMFS=y`: the root filesystem is packed into the
  kernel image, and the boot media holds only a FAT boot partition (GRUB or
  the Pi firmware, plus the kernel). After the `#` prompt appears, the boot
  stick / SD card can be removed and used to boot the next machine. Files
  written at runtime (nwipe PDFs, `/etc/nwipe`) live in RAM: copy receipts to
  a USB stick before power-off.
- **No networking.** No Ethernet, Wi-Fi or Bluetooth drivers, no IP stack, no
  network firmware, no DHCP/ifupdown scripts. The kernel keeps only the core
  socket layer (`CONFIG_NET` + `CONFIG_UNIX`) because eudev needs netlink and
  syslogd needs UNIX sockets.
- **Disk drivers built into the kernel (`=y`, not modules):** SATA (AHCI),
  NVMe, SCSI disk + SCSI generic (for hdparm/smartctl/sg3_utils), USB mass
  storage + UAS.
- **USB receipt filesystems built in:** FAT/FAT32 (vfat), exFAT, plus NTFS via
  ntfs-3g (FUSE) on the x86_64 and AArch64 PC images.

x86_64 uses the full custom kernel config `board/shredos-lite/linux.config`.
AArch64 and the Raspberry Pi 4 start from the upstream defconfig and apply
`board/common/linux-arm64-nwipe.fragment`, which switches networking off and
forces the disk/USB/filesystem drivers to built-in. On the Pi 4, `config.txt`
also turns the Wi-Fi and Bluetooth radios off (`disable-wifi`, `disable-bt`).

### Verbose single-job build

If you need easier-to-read logs during migration or troubleshooting:

```bash
make O=output/x86_64-efi -j1 V=1
```

## 5. Output Files

Each target writes its images to its own directory, and the final flashable
image is collected (with a SHA256 checksum) in a `release/` sub-directory:

```text
buildroot-2026.08.2/output/x86_64-efi/images/release/ShredOS-Lite-x86_64-efi-nwipe-v0.43.img
buildroot-2026.08.2/output/x86_64-bios/images/release/ShredOS-Lite-x86_64-bios-nwipe-v0.43.img
buildroot-2026.08.2/output/aarch64-efi/images/release/ShredOS-Lite-aarch64-efi-nwipe-v0.43.img
buildroot-2026.08.2/output/rpi4-64/images/release/ShredOS-Lite-rpi4-64-nwipe-v0.43.img
```

The `release/*.img` file is a hard link to `disk.img` (`sdcard.img` on the Pi 4),
so it takes no extra space. List them with:

```bash
ls -l ~/src/buildroot-2026.08.2/output/*/images/release/
```

### Testing in QEMU (x86_64)

Boot a **copy** so the built image stays untouched. The paths below are the Debian/Ubuntu `ovmf` package
paths. On Arch (`edk2-ovmf`), the files are in `/usr/share/edk2/x64/`.

```bash
cd ~/src/buildroot-2026.08.2
truncate -s 256M /tmp/blank-disk.img      # a throwaway second disk for nwipe to see

# UEFI
cp output/x86_64-efi/images/disk.img /tmp/boot-efi.img
cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/vars-efi.fd
qemu-system-x86_64 -M q35 -m 1024 -smp 2 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/vars-efi.fd \
  -drive file=/tmp/boot-efi.img,format=raw \
  -drive file=/tmp/blank-disk.img,format=raw

# BIOS
cp output/x86_64-bios/images/disk.img /tmp/boot-bios.img
qemu-system-x86_64 -M q35 -m 1024 -smp 2 \
  -drive file=/tmp/boot-bios.img,format=raw \
  -drive file=/tmp/blank-disk.img,format=raw
```

QEMU has no Raspberry Pi 4 machine, so the Pi 4 image can only be tested on a
real Pi 4.


## 6. Updating `nwipe`

Moving to a newer Buildroot does **not** automatically update `nwipe` if ShredOS-Lite is using its own custom `package/nwipe/` recipe.

Check the current version with:

```bash
grep -nE '^NWIPE_VERSION|^NWIPE_SITE|^NWIPE_SOURCE' ~/src/shredos-lite-external/package/nwipe/nwipe.mk
```

The recipe currently pins `v0.43`. To move to a newer upstream release, update `NWIPE_VERSION` and the sha256 in `nwipe.hash`. Since v0.43, nwipe requires `libnvme` (selected automatically by the package).

## 7. Cleaning the Build Tree

To remove generated files before committing source changes:

```bash
cd ~/src/buildroot-2026.08.2
make O=output/x86_64-efi clean   # one target
rm -rf output                       # all targets
```

Use `distclean` only if you intentionally want to reset the Buildroot configuration as well.

## 8. Arch Linux Notes

On the **legacy Buildroot 2025.11 tree**, native Arch builds could fail in `host-m4-1.4.20` when using Arch's default GCC 15 toolchain. That release series is EOL; use the current stable **2026.08.x** series.

For the **current Buildroot 2026.08.2 workflow**, start by building with Arch's normal compiler. (The GCC 14 pin in the defconfigs, described at the top of this document, applies to the *target* cross-compiler that Buildroot builds itself, not to your host compiler.)

If you hit a host-compiler regression on Arch and need a fallback, install `gcc14` from AUR and build with explicit compiler overrides:

```bash
yay -S gcc14
```

Then:

```bash
cd ~/src/buildroot-2026.08.2
CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 \
  make O=output/x86_64-efi BR2_EXTERNAL=../shredos-lite-external pc_x86_64_efi_defconfig

CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 \
  make O=output/x86_64-efi olddefconfig

CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 \
  make O=output/x86_64-efi
```

Arch's current `gcc` package is GCC 15.2.1, which is why the GCC 14 fallback can still be useful for older Buildroot trees.

## 9. Common Problems

### `cpio` missing

If Buildroot stops with a message saying `You must install 'cpio' on your build machine`, install the missing host package:

- Debian / Ubuntu: `sudo apt install cpio`
- Arch Linux: `sudo pacman -S cpio`

### `Permission denied` / `Error 126` in a post-build or post-image script

Buildroot runs the board scripts directly, so they must be executable. Uploading files through the GitHub web page, or extracting some zip files, drops the executable bit. Restore it and re-run the same `make` command:

```bash
chmod +x ../shredos-lite-external/board/*/*.sh ../shredos-lite-external/board/common/*.sh
make O=output/x86_64-efi    # use the same O= directory as before
```

To keep the fix in Git, commit the mode change with `git add --chmod=+x <file>`.

### Custom defconfig not found

Make sure the command is being run inside the Buildroot tree:

```bash
cd ~/src/buildroot-2026.08.2
make BR2_EXTERNAL=../shredos-lite-external list-defconfigs
```

If your external defconfigs do not appear, verify that `shredos-lite-external/` contains:

- `external.desc`
- `external.mk`
- `Config.in`
- `configs/pc_x86_64_efi_defconfig` and/or `configs/pc_x86_64_bios_defconfig`

### Old in-tree paths after migration

If you migrated from an older in-tree layout, make sure your defconfigs and board scripts no longer reference `board/pc/...` directly for project files.

For external-tree files, use:

```make
$(BR2_EXTERNAL_SHREDOS_LITE_PATH)/board/shredos-lite/...
```

while Buildroot-owned helpers such as `support/scripts/genimage.sh` should remain unchanged.

## 10. Recommended Git Workflow

Commit only the project-specific external tree files, not generated build output.

Typical source changes to commit:

- `shredos-lite-external/Config.in`
- `shredos-lite-external/external.desc`
- `shredos-lite-external/external.mk`
- `shredos-lite-external/configs/*`
- `shredos-lite-external/board/*` (all boards plus `board/common/`)
- `shredos-lite-external/package/nwipe/*`

Do **not** commit:

- `buildroot-2026.08.2/output/` (all per-target output directories)
- generated images
- downloaded tarballs
- temporary build artifacts

## 11. Quick Start Summary

### Debian / Ubuntu

```bash
sudo apt update
sudo apt install -y build-essential git libncurses-dev wget curl python3 bison flex unzip rsync xz-utils file bc cpio perl patch tar
cd ~/src/buildroot-2026.08.2
make O=output/x86_64-efi BR2_EXTERNAL=../shredos-lite-external pc_x86_64_efi_defconfig
make O=output/x86_64-efi olddefconfig
make O=output/x86_64-efi
```

### Arch Linux

```bash
sudo pacman -S --needed base-devel git ncurses wget curl python bison flex unzip rsync xz file bc cpio perl patch tar
cd ~/src/buildroot-2026.08.2
make O=output/x86_64-efi BR2_EXTERNAL=../shredos-lite-external pc_x86_64_efi_defconfig
make O=output/x86_64-efi olddefconfig
make O=output/x86_64-efi
```

### Arch Linux fallback with GCC 14

```bash
yay -S gcc14
cd ~/src/buildroot-2026.08.2
CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 make O=output/x86_64-efi BR2_EXTERNAL=../shredos-lite-external pc_x86_64_efi_defconfig
CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 make O=output/x86_64-efi olddefconfig
CC=gcc-14 HOSTCC=gcc-14 CXX=g++-14 HOSTCXX=g++-14 make O=output/x86_64-efi
```
