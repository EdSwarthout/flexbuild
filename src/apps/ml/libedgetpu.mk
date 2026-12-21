# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# libedgetpu - Google Coral Edge TPU runtime (libedgetpu.so.1), prebuilt.
#
# Installs the arm64 libedgetpu from the edgetpu_runtime release zip
# (google-coral/libedgetpu release-grouper), the same files its install.sh
# copies: libedgetpu.so.1.0 in /usr/lib/aarch64-linux-gnu and the USB
# accelerator udev rule. ML_EDGETPU_STD packages the throttled build and
# ML_EDGETPU_MAX the direct (maximum clock) build; the clock only matters for
# the USB accelerator. The PCIe/M.2 card also needs gasket_module.
# No compilation; see include/pkgbuild.mk for the pkgroot model.

libedgetpu_URL := $(subst ",,$(repo_edgetpu_runtime_url))
libedgetpu_ZIP := $(notdir $(libedgetpu_URL))
libedgetpu_FREQ := $(if $(CONFIG_ML_EDGETPU_MAX),direct,throttled)

$(eval $(call pkg_dirs,libedgetpu,apps/ml))

libedgetpu:
	@$(call dl_by_wget,edgetpu_runtime,$(libedgetpu_ZIP))
	 $(call fbprint_b,"libedgetpu $(libedgetpu_FREQ)")
	 $(call pkg_prepare_build,libedgetpu)
	 unzip -o -q $(FBDIR)/dl/$(libedgetpu_ZIP) -d $(libedgetpu_B) $(LOG_MUTE)
	 rt=$(libedgetpu_B)/edgetpu_runtime/libedgetpu
	 libdir=$(libedgetpu_PKGROOT)/usr/lib/aarch64-linux-gnu
	 install -d $$libdir
	 install -m 0644 $$rt/$(libedgetpu_FREQ)/aarch64/libedgetpu.so.1.0 $$libdir/
	 ln -sf libedgetpu.so.1.0 $$libdir/libedgetpu.so.1
	 install -D -m 0644 $$rt/edgetpu-accelerator.rules \
		$(libedgetpu_PKGROOT)/usr/lib/udev/rules.d/60-edgetpu-accelerator.rules
	 install -D -m 0644 $$rt/LICENSE \
		$(libedgetpu_PKGROOT)/usr/share/doc/libedgetpu1/LICENSE
	 $(call fbprint_d,"libedgetpu")

# Package the staged runtime into a Debian .deb using the control dir under
# src/apps/ml/libedgetpu/debian.
libedgetpu_deb: libedgetpu
	@bash $(FBDIR)/tools/build_deb.sh $(FBDIR)/src/apps/ml/libedgetpu
