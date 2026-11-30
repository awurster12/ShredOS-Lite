#!/bin/sh
# ppc64le: the root filesystem is an initramfs embedded in vmlinux (runs
# from RAM). The kernel and GRUB live only on the ISO built by
# post-image.sh, so nothing boot-related is needed inside the rootfs.
set -e

rm -rf "$TARGET_DIR/boot"
