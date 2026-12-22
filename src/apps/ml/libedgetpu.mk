# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# libedgetpu - Google Coral Edge TPU runtime (libedgetpu.so.1).
#
# libedgetpu compiles TensorFlow Lite sources into itself, so it only works
# with a TensorFlow Lite runtime of the same version. Two ways to get it,
# chosen with the "Edge TPU runtime and Python stack" Kconfig choice:
#
# ML_EDGETPU_PY313: build feranick/libedgetpu (Apache-2.0) from source with
#   its makefile_build, against the flexbuild tflite tree (the TF version of
#   the tflite_runtime Python module), flatbuffers, and Debian's abseil and
#   libusb from the sysroot.
#
# ML_EDGETPU_PY39: the 2022 prebuilt arm64 library from the edgetpu_runtime
#   release zip (google-coral/libedgetpu release-grouper), for pycoral 2.0.0
#   and tflite-runtime 2.5 in a Python 3.9 venv. Its license allows testing
#   use only.
#
# Either way the package ships libedgetpu.so.1.0 in /usr/lib/aarch64-linux-gnu
# and the USB accelerator udev rule. ML_EDGETPU_STD packages the throttled
# build and ML_EDGETPU_MAX the direct (maximum clock) one; the clock only
# matters for the USB accelerator. The PCIe/M.2 card also needs gasket_module.
# See include/pkgbuild.mk for the S/B/pkgroot/sysroot model.

libedgetpu_FREQ := $(if $(CONFIG_ML_EDGETPU_MAX),direct,throttled)
libedgetpu_comma := ,
# Built from source it links the flexbuild libflatbuffers and Debian abseil.
libedgetpu_DEPENDS := libusb-1.0-0$(libedgetpu_comma) udev$(if $(CONFIG_ML_EDGETPU_PY39),,$(libedgetpu_comma) flatbuffers$(libedgetpu_comma) libabsl20240722)
libedgetpu_LIBDIR = $(libedgetpu_PKGROOT)/usr/lib/aarch64-linux-gnu

ifeq ($(CONFIG_ML_EDGETPU_PY39),y)

libedgetpu_URL := $(subst ",,$(repo_edgetpu_runtime_url))
libedgetpu_ZIP := $(notdir $(libedgetpu_URL))

$(eval $(call pkg_dirs,libedgetpu,apps/ml))

libedgetpu:
	@$(call dl_by_wget,edgetpu_runtime,$(libedgetpu_ZIP))
	 $(call fbprint_b,"libedgetpu prebuilt $(libedgetpu_FREQ)")
	 $(call pkg_prepare_build,libedgetpu)
	 unzip -o -q $(FBDIR)/dl/$(libedgetpu_ZIP) -d $(libedgetpu_B) $(LOG_MUTE)
	 rt=$(libedgetpu_B)/edgetpu_runtime/libedgetpu
	 install -d $(libedgetpu_LIBDIR)
	 install -m 0644 $$rt/$(libedgetpu_FREQ)/aarch64/libedgetpu.so.1.0 $(libedgetpu_LIBDIR)/
	 ln -sf libedgetpu.so.1.0 $(libedgetpu_LIBDIR)/libedgetpu.so.1
	 install -D -m 0644 $$rt/edgetpu-accelerator.rules \
		$(libedgetpu_PKGROOT)/usr/lib/udev/rules.d/60-edgetpu-accelerator.rules
	 install -D -m 0644 $$rt/LICENSE \
		$(libedgetpu_PKGROOT)/usr/share/doc/libedgetpu1/LICENSE
	 $(call fbprint_d,"libedgetpu")

else

# makefile_build target and output directory for each clock.
libedgetpu_TARGET := $(if $(CONFIG_ML_EDGETPU_MAX),libedgetpu,libedgetpu-throttled)
# abseil libraries libedgetpu uses (flags, status, strings, synchronization,
# time, flat_hash_map); pkg-config adds what they depend on.
libedgetpu_ABSL := absl_flags_parse absl_flags_marshalling absl_status \
	absl_statusor absl_str_format absl_strings absl_synchronization \
	absl_time absl_hash absl_raw_hash_set

$(eval $(call pkg_dirs,libedgetpu,apps/ml,flatbuffers tflite))

libedgetpu: tflite
	@$(call download_repo,libedgetpu,apps/ml)
	 $(call patch_apply,libedgetpu,apps/ml)
	 $(call fbprint_b,"libedgetpu $(libedgetpu_FREQ)")
	 $(call pkg_make_sysroot,libedgetpu)
	 $(call pkg_prepare_build,libedgetpu)
	 sysroot=$(libedgetpu_SYSROOT)
	 export PKG_CONFIG_SYSROOT_DIR=$$sysroot
	 export PKG_CONFIG_LIBDIR=$$sysroot/usr/lib/aarch64-linux-gnu/pkgconfig:$$sysroot/usr/lib/pkgconfig:$$sysroot/usr/share/pkgconfig
	 # makefile_build puts the libraries before the objects on its link
	 # line, so they must not be linked --as-needed (dropped as unused):
	 # remove the --as-needed wrapper Debian's absl .pc files put around
	 # -latomic, and pass --no-as-needed below.
	 absl_libs=$$(pkg-config --libs $(libedgetpu_ABSL)) || exit 1
	 absl_libs=$$(echo "$$absl_libs" | sed -e 's/-Wl,--push-state,--as-needed//g' -e 's/-Wl,--pop-state//g')
	 # makefile_build links with -fuse-ld=gold, which the cross binutils do
	 # not have, so give the whole LDFLAGS list here (as upstream, but with
	 # the default linker and abseil from pkg-config). flatc is the native
	 # one the flatbuffers recipe installs, same version as TF uses.
	 env -u MAKEFLAGS -u MFLAGS -u MAKELEVEL \
	 $(MAKE) -C $(libedgetpu_S)/makefile_build -j$(JOBS) $(libedgetpu_TARGET) \
		BUILDROOT=$(libedgetpu_S) BUILDDIR=$(libedgetpu_B) \
		TFROOT=$(tflite_S) \
		CC="$(CROSS_COMPILE)gcc --sysroot=$$sysroot" \
		CXX="$(CROSS_COMPILE)g++ --sysroot=$$sysroot" \
		FLATC=/usr/local/bin/flatc \
		LIBEDGETPU_LDFLAGS="-Wl,-Map=$(libedgetpu_B)/output.map -shared \
			-Wl,--soname,libedgetpu.so.1 \
			-Wl,--version-script=$(libedgetpu_S)/tflite/public/libedgetpu.lds \
			-Wl,--no-undefined -Wl,--no-as-needed \
			-lflatbuffers $$absl_libs -lusb-1.0" $(LOG_MUTE) || exit 1
	 install -d $(libedgetpu_LIBDIR)
	 install -m 0644 $(libedgetpu_B)/$(libedgetpu_FREQ)/k8/libedgetpu.so.1.0 $(libedgetpu_LIBDIR)/
	 ln -sf libedgetpu.so.1.0 $(libedgetpu_LIBDIR)/libedgetpu.so.1
	 install -D -m 0644 $(libedgetpu_S)/debian/edgetpu-accelerator.rules \
		$(libedgetpu_PKGROOT)/usr/lib/udev/rules.d/60-edgetpu-accelerator.rules
	 install -D -m 0644 $(libedgetpu_S)/LICENSE \
		$(libedgetpu_PKGROOT)/usr/share/doc/libedgetpu1/LICENSE
	 $(call fbprint_d,"libedgetpu")

endif

# Package the staged runtime into a Debian .deb using the control dir under
# src/apps/ml/libedgetpu/debian, with Depends for the chosen build filled in.
# build_deb.sh takes the recipe name from the directory name, so the filled-in
# copy is made in a directory also called libedgetpu.
libedgetpu_deb: libedgetpu
	@d=$(libedgetpu_B)/deb/libedgetpu
	 rm -rf $$d && mkdir -p $$d
	 cp -a $(FBDIR)/src/apps/ml/libedgetpu/debian $$d/
	 sed -i 's/@LIBEDGETPU_DEPENDS@/$(libedgetpu_DEPENDS)/' $$d/debian/control
	 bash $(FBDIR)/tools/build_deb.sh $$d
