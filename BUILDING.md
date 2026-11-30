# Building ShredOS-Lite

This document covers building **ShredOS-Lite** with the current Buildroot-based workflow on both **Debian/Ubuntu** and **Arch Linux**.

The current recommended base is **Buildroot 2026.08.2** (latest stable release; it ships `libnvme` 1.16.2). ShredOS-Lite packages **nwipe v0.43** (which adds NVMe/SATA hardware sanitize and therefore requires `libnvme`).

> **Target compiler note:** Buildroot 2026.08.2 defaults to GCC 15, which compiles C as C23. The
> pinned Linux 6.1.24 kernel does not build with it (`cannot use keyword 'false' as enumeration
> constant`). The x86_64 (BIOS/UEFI) and AArch64 defconfigs therefore set `BR2_GCC_VERSION_14_X=y`
> (GCC 14.4.0). The Raspberry Pi 4 defconfig uses an external Bootlin toolchain and kernel 6.12, so it
> is unaffected. The IBM Power (ppc64le) defconfig uses kernel 6.18.7, which builds with the default
> GCC 15, so it is not pinned. This only concerns the cross-compiler Buildroot builds; your host compiler does not matter.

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
│   ├── shredos-lite-ppc64le/  (IBM Power: linux.fragment, GRUB, hybrid ISO)
│   └── shredos-lite-rpi4-64/
├── configs/
│   ├── pc_x86_64_bios_defconfig
│   ├── pc_x86_64_efi_defconfig
│   ├── pc_aarch64_efi_defconfig
│   ├── ppc64le_nwipe_defconfig
│   └── raspberrypi4_64_nwipe_defconfig
└── package/
    ├── grub2-ieee1275/        (GRUB for PowerPC Open Firmware, used by ppc64le)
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

### IBM Power (ppc64le) build

> **Untested on real hardware.** This target was built and boot-tested only in QEMU's
> `pseries` machine (an emulated PowerVM-style guest). It has not been run on a real PowerVM LPAR,
> through a VIOS, or on bare-metal OpenPOWER/Petitboot. Test it on a machine you can afford to
> experiment with before relying on it.

```bash
make O=output/ppc64le BR2_EXTERNAL=../shredos-lite-external ppc64le_nwipe_defconfig
make O=output/ppc64le olddefconfig
make O=output/ppc64le
```

This target builds its own ppc64le cross-compiler (GCC 15), so the first build takes noticeably
longer than the x86_64 ones. It runs on **POWER8 or newer** (little-endian), both as a PowerVM or
KVM guest (`pseries`) and on bare-metal OpenPOWER/OPAL machines (`powernv`).

Two extra downloads happen automatically:

- `package/grub2-ieee1275/` builds GRUB 2.14 for PowerPC Open Firmware. Buildroot's own `grub2`
  package has no PowerPC support.
- GRUB's firmware code is always **32-bit big-endian**, which Buildroot's ppc64le compiler cannot
  produce (`'-m32' not supported in this configuration`). The package therefore also downloads the
  prebuilt Bootlin `powerpc-e300c3--glibc--stable-2025.08-1` cross-compiler (about 80 MB,
  sha256-checked) and uses it **only** to compile GRUB. Nothing from it goes into the image.

The result is a **hybrid ISO**, `ShredOS-Lite-ppc64le-nwipe-v0.43.iso`:

- an ISO 9660 filesystem with `/ppc/bootinfo.txt`, GRUB (`/boot/grub/powerpc.elf`),
  `/boot/grub/grub.cfg` and the kernel (`/boot/vmlinux`, with the root filesystem built in);
- an MBR partition table with a **PReP boot partition** (type `0x41`) that holds the same GRUB, so
  firmware can boot the file after it is written raw to a USB stick or disk.

The kernel starts with `console=tty0 console=hvc0`. A root shell opens on `hvc0` (the HMC or
PowerVM virtual terminal, or the BMC serial-over-LAN console on OpenPOWER) and on `tty1` (the local
screen, if there is one). As on the other images, nwipe is started by typing `nwipe`.

#### Booting on PowerVM (LPAR) from virtual optical media

1. Copy the ISO to the VIOS and add it to the virtual media repository (as `padmin`):
   ```bash
   mkrep -sp rootvg -size 2G             # only if no repository exists yet
   mkvopt -name shredos-lite -file ShredOS-Lite-ppc64le-nwipe-v0.43.iso -ro
   mkvdev -fbo -vadapter vhostN          # creates a virtual optical device, e.g. vtopt0
   loadopt -disk shredos-lite -vtd vtopt0
   ```
2. On the HMC, activate the LPAR into **SMS**, choose *Select Boot Options* → *Install/Boot Device*
   → *CD/DVD*, and pick the virtual optical device.
3. Open the LPAR's virtual terminal. GRUB shows the **NWipe** entry and boots it after 2 seconds.
4. When the `#` prompt appears, the system runs from RAM and the virtual optical media can be
   unloaded (`unloadopt -vtd vtopt0`).

> **PowerVM caveat:** an LPAR normally sees only the **virtual disks** the VIOS gives it (vSCSI
> LUNs, logical volumes or NPIV Fibre Channel LUNs), not the physical drives. Wiping inside the LPAR
> erases those virtual disks. It does not securely erase the underlying physical drives, and ATA/NVMe
> sanitize commands generally do not reach them. To wipe the physical drives, do it from the VIOS
> side, give the LPAR a dedicated physical SAS/NVMe adapter, or boot the machine bare metal.

#### Booting bare-metal OpenPOWER / OPAL (Petitboot) from a USB stick

1. Write the ISO to a USB stick, the same way as the other images:
   ```bash
   sudo dd if=ShredOS-Lite-ppc64le-nwipe-v0.43.iso of=/dev/sdX bs=4M conv=fsync status=progress
   ```
2. Plug it into the machine and power on. Petitboot scans the stick, reads `/boot/grub/grub.cfg`
   from the ISO filesystem and lists an **NWipe** entry. Select it (Petitboot then boots the kernel
   directly, without GRUB).
3. Use the BMC console (`hvc0`) or a local screen and keyboard.

#### Known messages at boot (harmless)

GRUB prints `couldn't examine /ibm,secure-boot property` and, when booted from CD,
`invalid partition number` before showing its menu. Both are warnings from GRUB's Open Firmware
code; booting continues normally. nwipe prints `Install dmidecode!` because there is no SMBIOS on
PowerPC; its system report PDF therefore has an empty host UUID/serial field (the machine serial from
the device tree is still used as the customer contact name, as on the other images).

#### Testing in QEMU

On a Debian/Ubuntu host (`sudo apt-get install qemu-system-ppc`), boot the ISO as a CD with a
scratch NVMe disk to wipe:

```bash
qemu-img create -f raw scratch.img 64M
qemu-system-ppc64 -M pseries -cpu POWER8 -m 2048 -smp 2 -nographic \
  -drive if=none,id=cd,file=ShredOS-Lite-ppc64le-nwipe-v0.43.iso,format=raw,readonly=on \
  -device spapr-vscsi,id=scsi0 -device scsi-cd,drive=cd,bus=scsi0.0 \
  -drive if=none,id=nv,file=scratch.img,format=raw -device nvme,drive=nv,serial=SCRATCH1 \
  -boot d
```

To test it as a USB stick instead, replace the two CD lines with
`-drive if=none,id=usb,file=ShredOS-Lite-ppc64le-nwipe-v0.43.iso,format=raw -device qemu-xhci -device usb-storage,drive=usb`
and use `-boot c`. QEMU's `pseries` firmware (SLOF) is not PowerVM firmware and not Petitboot, so a
QEMU boot does not prove the image boots on real IBM hardware.

`BR2_EXTERNAL` only needs to be given once per output directory; it is remembered there.
To share downloaded sources between targets, export `BR2_DL_DIR=~/src/dl` before building.

### What is (and is not) in the image

ShredOS-Lite only carries what is needed to run nwipe and to save wipe
receipts to a USB stick:

- **Runs from RAM on every target.** All five defconfigs use
  `BR2_TARGET_ROOTFS_INITRAMFS=y`: the root filesystem is packed into the
  kernel image, and the boot media holds only a FAT boot partition (GRUB or
  the Pi firmware, plus the kernel; an ISO with GRUB and the kernel on ppc64le). After the `#` prompt appears, the boot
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
  ntfs-3g (FUSE) on the x86_64, AArch64 PC and ppc64le images.

x86_64 uses the full custom kernel config `board/shredos-lite/linux.config`.
AArch64 and the Raspberry Pi 4 start from the upstream defconfig and apply
`board/common/linux-arm64-nwipe.fragment`, which switches networking off and
forces the disk/USB/filesystem drivers to built-in. On the Pi 4, `config.txt`
also turns the Wi-Fi and Bluetooth radios off (`disable-wifi`, `disable-bt`).
IBM Power (ppc64le) starts from the upstream `ppc64le_defconfig` and applies
`board/shredos-lite-ppc64le/linux.fragment`. That fragment turns networking off
(including InfiniBand and the IBM virtual NICs) and loadable modules off, and builds in:

- the IBM PowerVM virtual SCSI and virtual Fibre Channel drivers (`ibmvscsi`, `ibmvfc`);
- the `ipr`, `mpt3sas` and `megaraid_sas` SAS/RAID drivers;
- virtio disks for KVM guests;
- the `hvc0` console.

The ppc64le boot media is an ISO instead of a FAT partition. There is no `dmidecode` on ppc64le,
because PowerPC has no SMBIOS; the machine serial for the nwipe report is read from
`/proc/device-tree/system-id` (or `serial-number`) instead.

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
buildroot-2026.08.2/output/ppc64le/images/release/ShredOS-Lite-ppc64le-nwipe-v0.43.iso
```

The `release/*.img` file is a hard link to `disk.img` (`sdcard.img` on the Pi 4;
`disk.iso` and a `.iso` name for ppc64le), so it takes no extra space. List them with:

```bash
ls -l ~/src/buildroot-2026.08.2/output/*/images/release/
```

The ppc64le kernel and its embedded root filesystem are also in `output/ppc64le/images/vmlinux`.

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
