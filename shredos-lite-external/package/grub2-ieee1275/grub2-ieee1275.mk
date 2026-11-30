################################################################################
#
# grub2-ieee1275
#
# GRUB for PowerPC Open Firmware. Same GRUB release as Buildroot's grub2
# package (which has no PowerPC platform), built for powerpc-ieee1275.
#
# GRUB's PowerPC firmware code is always 32-bit big-endian (-m32
# -mbig-endian). Buildroot's ppc64/ppc64le cross compiler is built without
# multilib and rejects -m32 ("'-m32' not supported in this configuration"),
# so for 64-bit targets GRUB's firmware code is compiled with a separate,
# prebuilt 32-bit big-endian PowerPC cross compiler: the Bootlin
# powerpc-e300c3 glibc stable 2025.08-1 toolchain (the same toolchain and
# sha256 that Buildroot 2026.08.2 itself lists). It is only used to build
# the boot loader; nothing from it ends up in the root filesystem.
# 32-bit PowerPC targets (e.g. a future PowerMac target) use the normal
# target compiler instead.
#
################################################################################

GRUB2_IEEE1275_VERSION = 2.14
GRUB2_IEEE1275_SITE = $(BR2_GNU_MIRROR)/grub
GRUB2_IEEE1275_SOURCE = grub-$(GRUB2_IEEE1275_VERSION).tar.xz
# Share the download with Buildroot's grub2 package.
GRUB2_IEEE1275_DL_SUBDIR = grub2
GRUB2_IEEE1275_LICENSE = GPL-3.0+
GRUB2_IEEE1275_LICENSE_FILES = COPYING
# host-grub2 provides grub-mkimage, host-xorriso builds the ISO.
GRUB2_IEEE1275_DEPENDENCIES = host-bison host-flex host-gawk host-grub2 \
	host-xorriso $(BR2_PYTHON3_HOST_DEPENDENCY)
GRUB2_IEEE1275_INSTALL_TARGET = NO
GRUB2_IEEE1275_INSTALL_IMAGES = YES

ifeq ($(BR2_powerpc64)$(BR2_powerpc64le),y)
GRUB2_IEEE1275_PPC32_TC_SOURCE = powerpc-e300c3--glibc--stable-2025.08-1.tar.xz
GRUB2_IEEE1275_EXTRA_DOWNLOADS = \
	https://toolchains.bootlin.com/downloads/releases/toolchains/powerpc-e300c3/tarballs/$(GRUB2_IEEE1275_PPC32_TC_SOURCE)
GRUB2_IEEE1275_PPC32_TC_DIR = $(@D)/ppc32-toolchain
GRUB2_IEEE1275_FW_CROSS = $(GRUB2_IEEE1275_PPC32_TC_DIR)/bin/powerpc-linux-
# Generic 32-bit PowerPC code, not tuned for the e300c3 core.
GRUB2_IEEE1275_FW_CFLAGS = -O2 -mcpu=powerpc

define GRUB2_IEEE1275_EXTRACT_PPC32_TOOLCHAIN
	mkdir -p $(GRUB2_IEEE1275_PPC32_TC_DIR)
	$(call suitable-extractor,$(GRUB2_IEEE1275_PPC32_TC_SOURCE)) \
		$(GRUB2_IEEE1275_DL_DIR)/$(GRUB2_IEEE1275_PPC32_TC_SOURCE) | \
		$(TAR) --strip-components=1 -C $(GRUB2_IEEE1275_PPC32_TC_DIR) $(TAR_OPTIONS) -
endef
GRUB2_IEEE1275_POST_EXTRACT_HOOKS += GRUB2_IEEE1275_EXTRACT_PPC32_TOOLCHAIN
else
GRUB2_IEEE1275_FW_CROSS = $(TARGET_CROSS)
GRUB2_IEEE1275_FW_CFLAGS = $(TARGET_CFLAGS)
endif

# As in grub2.mk: CC builds GRUB's host-side utilities (with the normal
# target compiler), TARGET_CC builds the firmware code.
GRUB2_IEEE1275_CONF_ENV = \
	CPP="$(TARGET_CC) -E" \
	TARGET_CC="$(GRUB2_IEEE1275_FW_CROSS)gcc" \
	TARGET_CFLAGS="$(GRUB2_IEEE1275_FW_CFLAGS) -Os" \
	TARGET_CPPFLAGS="-Os -fno-stack-protector" \
	TARGET_LDFLAGS="-Os" \
	TARGET_NM="$(GRUB2_IEEE1275_FW_CROSS)nm" \
	TARGET_OBJCOPY="$(GRUB2_IEEE1275_FW_CROSS)objcopy" \
	TARGET_STRIP="$(GRUB2_IEEE1275_FW_CROSS)strip" \
	TARGET_RANLIB="$(GRUB2_IEEE1275_FW_CROSS)ranlib"

define GRUB2_IEEE1275_CONFIGURE_CMDS
	mkdir -p $(@D)/build
	cd $(@D)/build && \
	$(TARGET_CONFIGURE_OPTS) \
	$(TARGET_CONFIGURE_ARGS) \
	$(GRUB2_IEEE1275_CONF_ENV) \
	../configure \
		--target=powerpc \
		--with-platform=ieee1275 \
		--host=$(GNU_TARGET_NAME) \
		--build=$(GNU_HOST_NAME) \
		--prefix=/ \
		--exec-prefix=/ \
		--disable-grub-mkfont \
		--enable-efiemu=no \
		ac_cv_lib_lzma_lzma_code=no \
		--enable-device-mapper=no \
		--enable-libzfs=no \
		--disable-nls \
		--disable-werror
endef

define GRUB2_IEEE1275_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)/build
endef

# Install into a private staging dir, then publish only the platform
# module directory (core modules, bootinfo.txt, grub.chrp) to images/.
define GRUB2_IEEE1275_INSTALL_IMAGES_CMDS
	rm -rf $(@D)/inst $(BINARIES_DIR)/grub-powerpc-ieee1275
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)/build DESTDIR=$(@D)/inst install
	cp -a $(@D)/inst/lib/grub/powerpc-ieee1275 $(BINARIES_DIR)/grub-powerpc-ieee1275
endef

$(eval $(generic-package))
