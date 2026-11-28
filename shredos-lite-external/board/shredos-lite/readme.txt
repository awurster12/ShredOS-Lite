ShredOS-Lite x86_64 board files (UEFI and BIOS)
================================================

This directory holds the x86_64 board files used by
configs/pc_x86_64_efi_defconfig and configs/pc_x86_64_bios_defconfig.
The full build instructions are in BUILDING.md in the repository root.

Files
-----

  Both images run entirely from RAM: the root filesystem is an initramfs
  built into bzImage, so the USB stick can be removed once the prompt
  appears.

  linux.config        Kernel config for both x86_64 targets. No networking
                      (no IP stack, no Ethernet/Wi-Fi/Bluetooth drivers).
                      SATA (AHCI), NVMe, SCSI disk/generic, USB storage + UAS,
                      VFAT, exFAT and NLS are built in (=y).
  grub-efi.cfg        GRUB menu for the UEFI image.
  grub-bios.cfg       GRUB menu for the BIOS image (loads /boot/bzImage
                      from the FAT boot partition; no root= needed).
  genimage-efi.cfg    UEFI disk layout (GPT, EFI system partition).
  genimage-bios.cfg   BIOS disk layout (MBR + GRUB core + one FAT partition
                      with boot/bzImage and boot/grub/grub.cfg).
  post-image-efi.sh   Runs genimage, then ../common/finalize-artifacts.sh.
  post-image-bios.sh  Same, for the BIOS image (also copies GRUB's MBR
                      boot code, boot.img, from the grub2 build directory).
  post-build.sh       Runs on the target root filesystem before imaging.
  overlay/            Files copied into the root filesystem.
  patches/            Package patches/hashes for this board.
  linux-nwipe.config  Not referenced by any defconfig (kept from older
                      layouts; linux.config is the one in use).

1. Build
--------

  Run from the Buildroot tree (Buildroot 2026.08.2). Each target gets its own
  output directory:

  $ make O=output/x86_64-efi  BR2_EXTERNAL=<path>/shredos-lite-external pc_x86_64_efi_defconfig
  $ make O=output/x86_64-efi

  $ make O=output/x86_64-bios BR2_EXTERNAL=<path>/shredos-lite-external pc_x86_64_bios_defconfig
  $ make O=output/x86_64-bios

2. Write the image
------------------

  The flashable image and its checksum are in:

    output/x86_64-efi/images/release/ShredOS-Lite-x86_64-efi-nwipe-v0.43.img
    output/x86_64-bios/images/release/ShredOS-Lite-x86_64-bios-nwipe-v0.43.img

  Write it to a USB stick. dd erases the whole target device, so check
  the device name with lsblk first:

  $ sudo dd if=<image> of=/dev/sdX bs=4M conv=fsync status=progress

  Then boot the target PC from the stick. In the case of UEFI boot you
  might need to disable Secure Boot in the firmware setup.

3. Emulation in QEMU
--------------------

  See "Testing in QEMU (x86_64)" in BUILDING.md. Boot a copy of the image
  so the built one stays untouched. The kernel has no network
  drivers, so the QEMU network options (-net nic / -net user) do nothing.
