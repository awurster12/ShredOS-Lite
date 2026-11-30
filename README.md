# ShredOS-Lite

ShredOS-Lite is a lightweight, Buildroot-based ShredOS image for disk erasure with **nwipe**. It boots straight to a root shell on the console; type `nwipe` to start wiping.

**One stick, many machines.** Every image copies the whole system into RAM while it boots. Once the `#` prompt appears you can unplug the boot stick (or SD card) and use it to boot the next machine.

This repository contains the source and project files used to build modern ShredOS-Lite releases.

## Start here

If you are here to **use ShredOS-Lite**, the easiest option is to download the latest ready-to-use release from the **Releases** page.

If you are here to **build ShredOS-Lite from source**, start with [BUILDING.md](BUILDING.md).

## Recommended version

For the best experience, use **v1.0.3 or newer**.

Version 1.0.3 updates the project to a newer Buildroot base, a newer nwipe version, and a cleaner source layout that is easier to build and maintain.

If you are working with **v1.0.2 or older**, see [README_LEGACY.md](../../blob/archive/README_LEGACY.md).

## What the current source builds

| | |
|---|---|
| **nwipe** | v0.43 (adds NVMe/SATA hardware sanitize; uses `libnvme`) |
| **Buildroot base** | 2026.08.2 (latest stable release) |
| **Linux kernel** | 6.1.24 (x86_64, AArch64), Raspberry Pi kernel 6.12 (Pi 4), 6.18.7 (ppc64le, PowerMac) |

Seven images can be built, each in its own output directory:

| Target | Image file | Use it on |
|---|---|---|
| x86_64 UEFI | `ShredOS-Lite-x86_64-efi-nwipe-v0.43.img` | Modern PCs (UEFI firmware) |
| x86_64 BIOS | `ShredOS-Lite-x86_64-bios-nwipe-v0.43.img` | Older PCs or legacy/CSM boot |
| AArch64 UEFI | `ShredOS-Lite-aarch64-efi-nwipe-v0.43.img` | Generic 64-bit ARM machines with UEFI |
| Raspberry Pi 4 | `ShredOS-Lite-rpi4-64-nwipe-v0.43.img` | Raspberry Pi 4 / 400 / CM4 (written to a micro-SD card) |
| IBM Power (ppc64le) | `ShredOS-Lite-ppc64le-nwipe-v0.43.iso` | IBM POWER8 or newer: PowerVM LPARs (virtual optical via the VIOS) and bare-metal OpenPOWER/OPAL machines (USB stick, Petitboot). **New and untested on real hardware**; see [BUILDING.md](BUILDING.md#ibm-power-ppc64le-build) |
| Apple PowerMac G3/G4 | `ShredOS-Lite-powermac-g3g4-nwipe-v0.43.iso` | New World Macs (1998 and later) with a G3 or G4: Blue & White G3, iMac G3, Power Mac/iMac/eMac/Mac mini/PowerBook/iBook G4 (CD, or USB stick on models that can boot USB). **New and untested on real hardware**; see [BUILDING.md](BUILDING.md#apple-powermac-builds-g3g4-and-g5) |
| Apple PowerMac G5 | `ShredOS-Lite-powermac-g5-nwipe-v0.43.iso` | Power Mac G5, iMac G5 and Xserve G5 (CD or USB stick). **New and untested on real hardware**; see [BUILDING.md](BUILDING.md#apple-powermac-builds-g3g4-and-g5) |

Each image comes with a `SHA256SUMS` file for checking the download.

### What is in the image, and what is not

ShredOS-Lite carries only what is needed to run nwipe and to save wipe receipts to a USB stick:

- **Runs entirely from RAM** on every image. The boot stick holds only the boot loader and the kernel, with the root filesystem built into the kernel (an initramfs). Nothing is read from the stick after boot.
- **No networking at all.** There are no Ethernet, Wi-Fi or Bluetooth drivers, no IP stack, no network firmware and no network commands. On the Raspberry Pi 4, the Wi-Fi and Bluetooth radios are also switched off in the firmware configuration.
- **Disk drivers are built into the kernel:** SATA (AHCI), NVMe, SCSI disks, and USB mass storage (including UAS).
- **Receipt storage:** USB sticks formatted **FAT32** or **exFAT** can be mounted to copy nwipe's PDF reports. NTFS support (ntfs-3g) is included on the x86_64 and AArch64 PC images.
- **Disk tools** for checking drives before or after a wipe: `smartctl`, `hdparm`, `nvme`, `dmidecode` (on the four x86_64 and ARM images).
- **IBM Power (ppc64le) image:** also runs from RAM with no networking. It adds the IBM PowerVM virtual SCSI/Fibre Channel drivers and the `ipr`, `mpt3sas` and `megaraid_sas` SAS/RAID drivers, includes NTFS support, and has no `dmidecode` (PowerPC has no SMBIOS; the machine serial is read from the device tree instead). On a PowerVM LPAR, nwipe sees only the virtual disks the VIOS gives that partition.
- **Apple PowerMac images (G3/G4 and G5):** also run from RAM with no networking (no AirPort Wi-Fi or Bluetooth). They add the Mac IDE/ATA, G5 SATA, FireWire, add-in SATA/SCSI card and NVMe drivers, ADB and USB keyboards, and fan/temperature control so a long wipe cannot overheat the machine. They include NTFS support and have no `dmidecode`; the serial is read from the device tree and older Macs report `UNKNOWN`. Allow at least 256 MB of RAM. To boot from CD, hold **C** at startup; booting from USB needs an Open Firmware command (see [BUILDING.md](BUILDING.md#booting-a-powermac-from-a-usb-stick)).

## Using an image

1. Download the image for your machine and its `SHA256SUMS` file, then check it:
   ```bash
   sha256sum -c SHA256SUMS
   ```
2. Write it to a USB stick (or a micro-SD card for the Pi 4). On Linux:
   ```bash
   lsblk -o NAME,SIZE,MODEL,TRAN            # find the stick, e.g. /dev/sdX (TRAN = usb)
   sudo dd if=ShredOS-Lite-x86_64-efi-nwipe-v0.43.img of=/dev/sdX bs=4M conv=fsync status=progress
   ```
   **`dd` erases the target device completely.** Double-check the device name, and never pick an internal disk. On Windows, Raspberry Pi Imager or Rufus (in DD mode) do the same job.
3. Boot the target machine from the stick. On UEFI machines you may need to turn off Secure Boot.
   When the `#` prompt appears, the stick can be removed and used to boot the next machine.
4. At the `#` prompt, type `nwipe`. At boot, ShredOS-Lite writes the machine's serial number (read with `dmidecode`) into nwipe's configuration files in `/etc/nwipe/`.

### Saving wipe receipts to a USB stick

Plug in a **second** USB stick formatted FAT32 or exFAT. From the ShredOS-Lite shell:

```sh
ls -l /dev/disk/by-id/ | grep usb-       # find the receipt stick, e.g. sdc
mkdir -p /mnt/usb
mount /dev/sdc1 /mnt/usb                 # FAT32; use the partition of YOUR receipt stick
# for an exFAT stick use:  mount -t exfat /dev/sdc1 /mnt/usb
cp *.pdf /mnt/usb/
umount /mnt/usb
```

nwipe writes its PDF reports to the folder it was started from, unless its configuration says otherwise.

**Copy the receipts before you shut down.** The system runs from RAM on every image, so anything not copied to a USB stick is lost at power-off. Use a second USB stick for receipts.

## What you will find in this repository

This repository contains the ShredOS-Lite project files and documentation needed to build current versions of ShredOS-Lite.

Important files:

- `shredos-lite-external/` — project-specific Buildroot files (a `br2-external` tree: board files, defconfigs and the nwipe package recipe)
- [BUILDING.md](BUILDING.md) — current build instructions for Debian/Ubuntu and Arch Linux
- [RELEASING.md](RELEASING.md) — release preparation notes

## What should I do next?

### I just want to use ShredOS-Lite
Go to the **Releases** page and download the latest release image. Then follow [Using an image](#using-an-image) above.

### I want to build the latest version from source
Read [BUILDING.md](BUILDING.md).

### I need to rebuild an older release
Read [README_LEGACY.md](../../blob/archive/README_LEGACY.md).

## Building the current version

Current build instructions are in [BUILDING.md](BUILDING.md).

That guide includes:

- Debian/Ubuntu prerequisites
- Arch Linux prerequisites
- the current Buildroot 2026.08.2 workflow, with one output directory per target
- where the finished images and checksums end up
- QEMU test commands
- notes about nwipe updates
- troubleshooting and cleanup steps

## Older releases

Older ShredOS-Lite releases such as **v1.0.2 and earlier** used an older layout and may need extra workarounds on newer systems.

If you need to work with one of those older source packages, use [README_LEGACY.md](../../blob/archive/README_LEGACY.md).

## Purpose of this repository

The purpose of this repository is to provide a clear, maintained source home for ShredOS-Lite along with build documentation for current users and contributors.

If you are looking for the latest source, use this repository.  
If you are looking for ready-to-use build artifacts, use the **Releases** page.
