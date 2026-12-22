# Copyright 2025-2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# gasket_module - Coral Gasket Driver, out-of-tree kernel modules.
#
# The Coral Gasket Driver allows usage of the Coral Edge TPU
# (https://coral.ai/) on Linux systems. It contains two modules:
#
# * gasket: Google ASIC Software, Kernel Extensions, and Tools, a top level
#   driver for lightweight communication with Google ASICs.
# * apex: the Edge TPU v1 driver.
#
# See include/pkgbuild.mk for the S/B/pkgroot/sysroot model. This module has
# NO package dependencies, so it builds directly against the read-only base
# sysroot and installs only into its own pkgroot (Yocto ${D}).

$(eval $(call pkg_dirs,gasket_module,linux))

gasket_module: $(KERNEL_IMAGE)
	@$(call download_repo,gasket_module,linux)
	 $(call patch_apply,gasket_module,linux)
	 $(call fbprint_b,"gasket_module")
	 $(call pkg_make_sysroot,gasket_module)
	 $(call pkg_prepare_build,gasket_module)
	 cd $(gasket_module_S)/src
	 krelease=$$(cat "$(KOUTDIR)/include/config/kernel.release" 2>/dev/null)
	 # Clean first: kbuild does not always recompile an external module
	 # after a kernel config change, and a stale object can read kernel
	 # structs at old offsets (apex then fails to claim its BAR).
	 $(MAKE) clean KERNEL_DIR=$(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	 $(MAKE) KERNEL_DIR=$(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	 # Copy the .ko files instead of 'make modules_install', which would also
	 # write modules.* depmod files that belong to the kernel-modules package.
	 moddir=$(gasket_module_PKGROOT)/lib/modules/"$$krelease"/updates/gasket
	 mkdir -p "$$moddir"
	 cp -f gasket.ko apex.ko "$$moddir"/
	 # Udev rule from upstream debian/gasket-dkms.udev, installed where
	 # dh_installudev would put it.
	 mkdir -p $(gasket_module_PKGROOT)/usr/lib/udev/rules.d
	 cp -f $(gasket_module_S)/debian/gasket-dkms.udev \
		$(gasket_module_PKGROOT)/usr/lib/udev/rules.d/60-gasket-dkms.rules
	 $(call fbprint_d,"gasket_module")

# Package the built kernel modules into a Debian .deb using the control dir
# under src/linux/gasket_module/debian. Requires 'make gasket_module' to have
# populated the recipe pkgroot first.
gasket_module_deb: gasket_module
	@DEBDIR="$(LINUX_MODULES_DEBDIR)" bash $(FBDIR)/tools/build_deb.sh $(FBDIR)/src/linux/gasket_module
