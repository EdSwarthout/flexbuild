#
# Copyright 2017-2023,2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause


# The in-tree kernel modules are installed straight into the "kmod" recipe
# pkgroot (Yocto ${D}) so that kmod_deb can package them without any extra copy.
# Point KMODULE_DIR at that pkgroot; 'make linux' runs modules_install here.
$(eval $(call pkg_dirs,kmod,linux))
KMODULE_DIR := $(kmod_PKGROOT)
LINUX_EXTRA_CONFIGS := $(strip $(subst ",,$(CONFIG_LINUX_EXTRA_CONFIG)))


dl-kernel dl-linux:
	@$(call download_repo,linux,linux)
	$(call patch_apply,linux,linux)
	$(call fbprint_b,"linux with $(KERNEL_BRANCH)")
	mkdir -p $(KOUTDIR)/tmp
	for cfg in $(LINUX_EXTRA_CONFIGS); do \
		if [ -f "$(FBDIR)/configs/linux/$$cfg" ]; then \
			cp -f "$(FBDIR)/configs/linux/$$cfg" $(KERNEL_PATH)/arch/arm64/configs/; \
		fi; \
	done
	$(call fbprint_n,"Total Config List = $(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS)")
	$(MAKE) $(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS) -C $(KERNEL_PATH) O=$(KOUTDIR) 1>/dev/null 2>&1
	$(call FB_OUT,kernel source: $(PKGDIR)/linux/linux)


kernel-menuconfig linux-menuconfig:
	@$(MAKE) dl-kernel
	$(MAKE) menuconfig -C $(KERNEL_PATH) O=$(KOUTDIR)
	$(call FB_OUT,The kernel configuration is complete. 'make linux' regenerates .config and discards these changes.)
	$(call FB_OUT,To keep them, run 'make linux-fragment FRAGMENT=<name>.config' first.)

# linux-fragment - save the changes made with linux-menuconfig as a config
# fragment in configs/linux/, so 'make linux' applies them through
# CONFIG_LINUX_EXTRA_CONFIG. By default the fragment is the difference between
# .config.old (the generated config before menuconfig) and .config (as saved
# from menuconfig). Run it after a single menuconfig session: a second session
# replaces .config.old with the first session's result.
#   make linux-fragment FRAGMENT=<name>.config [BASE_CONFIG=<file>] [NEW_CONFIG=<file>] [FORCE=1]
BASE_CONFIG ?= $(KOUTDIR)/.config.old
NEW_CONFIG ?= $(KOUTDIR)/.config

linux-fragment:
	@if [ -z "$(FRAGMENT)" ]; then
		$(call fbprint_e,Usage: make linux-fragment FRAGMENT=<name>.config [BASE_CONFIG=<file>] [NEW_CONFIG=<file>] [FORCE=1])
		exit 1
	fi
	case "$(FRAGMENT)" in */*) $(call fbprint_e,FRAGMENT must be a file name; it is written to configs/linux/); exit 1;; esac
	out="$(FBDIR)/configs/linux/$(FRAGMENT)"
	for f in "$(BASE_CONFIG)" "$(NEW_CONFIG)"; do
		[ -f "$$f" ] || { $(call fbprint_e,$$f not found; run 'make linux-menuconfig' first); exit 1; }
	done
	if [ -e "$$out" ] && [ "$(FORCE)" != "1" ]; then
		$(call fbprint_e,$$out already exists; add FORCE=1 to overwrite it)
		exit 1
	fi
	tmp=$$(mktemp)
	python3 "$(KERNEL_PATH)/scripts/diffconfig" -m "$(BASE_CONFIG)" "$(NEW_CONFIG)" > "$$tmp"
	if [ ! -s "$$tmp" ]; then
		rm -f "$$tmp"
		$(call fbprint_w,No differences between $(BASE_CONFIG) and $(NEW_CONFIG); nothing written)
		exit 1
	fi
	mkdir -p "$(FBDIR)/configs/linux"
	mv -f "$$tmp" "$$out"
	chmod 644 "$$out"
	$(call FB_OUT,Wrote $$(wc -l < "$$out") options to $$out)
	$(call FB_OUT,Add it last in CONFIG_LINUX_EXTRA_CONFIG='$(strip $(LINUX_EXTRA_CONFIGS) $(FRAGMENT))')
	$(call FB_OUT,Set CONFIG_LINUX_EXTRA_CONFIG with 'make menuconfig' (Extra linux kernel configuration) or in your change_config then run 'make linux')

# linux-reuse-check - succeed only if the kernel already built for this SoC
# family can be reused as-is: the installed Image, its config and the modules
# exist, and the config 'make linux' would generate now (KERNEL_CFG plus
# CONFIG_LINUX_EXTRA_CONFIG) matches the config that Image was built with.
# The config is generated in a temporary directory; the build is not touched.
linux-reuse-check:
	@krelease=$$(cat "$(KOUTDIR)/include/config/kernel.release" 2>/dev/null || true)
	built_cfg="$(KTGT_DIR)/config-$$krelease"
	moddir="$(KMODULE_DIR)/lib/modules/$$krelease"
	fail() { $(call fbprint_e,Kernel reuse check failed: $$1); exit 1; }
	[ -n "$$krelease" ] || fail "no kernel build in $(KOUTDIR)"
	[ -f "$(KERNEL_IMAGE)" ] || fail "$(KERNEL_IMAGE) not found"
	[ -f "$$built_cfg" ] || fail "$$built_cfg not found"
	[ -d "$$moddir" ] || fail "$$moddir not found"
	cmp -s "$(KOUTDIR)/modules.builtin" "$$moddir/modules.builtin" || \
		fail "modules in $$moddir are not from the kernel in $(KOUTDIR)"
	[ -x "$(KERNEL_PATH)/scripts/diffconfig" ] || fail "kernel source not found in $(KERNEL_PATH)"
	for cfg in $(LINUX_EXTRA_CONFIGS); do
		if [ -f "$(FBDIR)/configs/linux/$$cfg" ]; then
			cp -f "$(FBDIR)/configs/linux/$$cfg" $(KERNEL_PATH)/arch/arm64/configs/
		fi
	done
	tmp=$$(mktemp -d)
	trap 'rm -rf "$$tmp"' EXIT
	$(MAKE) $(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS) -C $(KERNEL_PATH) O=$$tmp 1>/dev/null 2>&1 || \
		fail "could not generate the config for $(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS)"
	diff=$$(python3 "$(KERNEL_PATH)/scripts/diffconfig" "$$built_cfg" "$$tmp/.config")
	if [ -n "$$diff" ]; then
		echo "$$diff" | head -20
		fail "$(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS) differs from $$built_cfg ($$(echo "$$diff" | wc -l) options)"
	fi
	$(call FB_OUT,Kernel $$krelease in $(KTGT_DIR) matches $(KERNEL_CFG) $(LINUX_EXTRA_CONFIGS) and can be reused)

linux $(KERNEL_IMAGE):
	@$(MAKE) dl-kernel
	mkdir -p $(KTGT_DIR)
	[ ! -e $(FBOUTDIR)/linux/kernel ] && ln -sf linux $(FBOUTDIR)/linux/kernel || true
	$(MAKE) all -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	$(MAKE) zinstall INSTALL_PATH=$(KTGT_DIR) -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	cp -f $(KOUTDIR)/arch/arm64/boot/Image* $(KTGT_DIR)
	\
	$(MAKE) modules -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	mkdir -p $(KMODULE_DIR)
	$(MAKE) modules_install INSTALL_MOD_PATH=$(KMODULE_DIR) -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	krelease=$$(cat "$(KOUTDIR)/include/config/kernel.release" 2>/dev/null)
	rm -rf $(KMODULE_DIR)/lib/modules/"$$krelease"/build
	cp -f $(KOUTDIR)/arch/arm64/boot/dts/freescale/$(DTBSTR) $(KTGT_DIR)
	$(call fbprint_d,"linux $(KERNEL_BRANCH) in $(KTGT_DIR)")

# linux-headers - Yocto-like install into its own per-recipe pkgroot.
# The kheader recipe reuses the kernel source tree (S = $(PKGDIR)/linux/linux)
# but only installs the exported UAPI headers into its own pkgroot (Yocto ${D}).
# It does not cross-compile, so no recipe-sysroot is needed; it just uses its own
# dedicated build/pkgroot directories. See include/pkgbuild.mk.
$(eval $(call pkg_dirs,kheader,linux))
kheader_S := $(PKGDIR)/linux/linux

linux-headers $(KHEADER_FILE): $(KERNEL_IMAGE)
	@$(call download_repo,linux,linux)
	 $(call pkg_prepare_build,kheader)
	 mkdir -p $(kheader_PKGROOT)/usr
	 $(MAKE) headers_install INSTALL_HDR_PATH=$(kheader_PKGROOT)/usr -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	 $(call fbprint_d,"linux-headers")


# ------------------------------
# Build Debian kernel packages
# ------------------------------
linux-deb: $(KERNEL_IMAGE)
	@$(call fbprint_b,linux debian packages)
	mkdebian_file=$(PKGDIR)/linux/linux/scripts/package/mkdebian
	if [ -f $$mkdebian_file ]; then \
		sed -i '/^ libssl-dev:native,/ s/, libssl-dev.*/,/' $$mkdebian_file; \
	fi
	# Remove stale .deb from previous builds so only the packages produced by
	# this run are copied. bindeb-pkg auto-increments the Debian revision on
	# every build, and the old files are never cleaned by the kernel tree, so
	# without this the *.deb glob below would pick up every past revision.
	rm -f $(KERNEL_OUTPUT_PATH)/*.deb
	$(MAKE) bindeb-pkg -C $(KERNEL_PATH) O=$(KOUTDIR) LOCALVERSION=-$(socfamily) $(LOG_MUTE)
	mkdir -p $(FBOUTDIR)/images
	cp -f $(KERNEL_OUTPUT_PATH)/*.deb $(FBOUTDIR)/images/
	$(call fbprint_d,"linux-deb in: $(FBOUTDIR)/images")


# ------------------------------
# Package the in-tree kernel modules into a Debian .deb using the shared
# flexbuild packaging engine (tools/build_deb.sh). Because KMODULE_DIR is the
# kmod recipe pkgroot ($(kmod_PKGROOT)), 'make linux' already ran
# modules_install straight into the packaging directory, so there is no extra
# copy here. Control files live under src/linux/kmod/debian.
#
# Note: do NOT call pkg_prepare_build here - that would wipe the pkgroot the
# linux target just populated.
# ------------------------------
kmod_deb: $(KERNEL_IMAGE)
	@#$(call fbprint_b,linux kernel-modules debian package)
	if [ ! -d "$(kmod_PKGROOT)/lib/modules" ]; then \
		$(call fbprint_e,"$(kmod_PKGROOT)/lib/modules not found; run 'make linux' first"); \
		exit 1; \
	fi
	# Drop the build/source symlinks that point back into the build tree; they
	# are useless (and dangling) on the target and would bloat the package.
	for d in $(kmod_PKGROOT)/lib/modules/*; do \
		rm -f "$$d/build" "$$d/source"; \
	done
	@DEBDIR="$(LINUX_MODULES_DEBDIR)" bash $(FBDIR)/tools/build_deb.sh $(FBDIR)/src/linux/kmod $(socfamily)




