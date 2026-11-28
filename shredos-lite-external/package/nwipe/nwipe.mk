################################################################################
#
# nwipe
#
################################################################################

NWIPE_VERSION = v0.43
NWIPE_SOURCE = nwipe-$(NWIPE_VERSION).tar.gz
NWIPE_SITE = $(call github,martijnvanbrummelen,nwipe,$(NWIPE_VERSION))

NWIPE_LICENSE = GPL-2.0+
NWIPE_LICENSE_FILES = COPYING
# libnvme is required by default since v0.42/0.43 (NVMe hardware sanitize).
NWIPE_DEPENDENCIES = host-pkgconf ncurses parted libconfig libnvme
NWIPE_AUTORECONF = YES

$(eval $(autotools-package))
