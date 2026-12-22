# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# edgetpu_examples - Coral Edge TPU Python examples.
#
# pycoral classify_image.py and detect_image.py (Apache-2.0) with the Edge TPU
# models, labels and images they use from google-coral/test_data, all pinned
# in sdk.yml, plus the edgetpu-setup, edgetpu-list and edgetpu-demo commands
# from src/apps/ml/edgetpu_examples/files.
#
# The Python they run on depends on the Edge TPU stack:
# ML_EDGETPU_PY313: Debian's python3 with python3-pycoral (pycoral recipe),
#   tflite_runtime from the tflite recipe, python3-numpy and python3-pil.
# ML_EDGETPU_PY39: pycoral 2.0.0 only has wheels up to Python 3.9, so
#   edgetpu-setup, run once on the board, uses uv (UTILS_UV) to create a
#   Python 3.9 venv in /opt/edgetpu/venv.
# No compilation; see include/pkgbuild.mk for the pkgroot model.

edgetpu_examples_comma := ,
edgetpu_examples_STACK := $(if $(CONFIG_ML_EDGETPU_PY39),py39,py313)
edgetpu_examples_BIN := edgetpu-list edgetpu-demo \
	$(if $(CONFIG_ML_EDGETPU_PY39),edgetpu-setup)
edgetpu_examples_DEPENDS := $(strip $(if $(CONFIG_ML_EDGETPU_PY39),\
	libedgetpu1$(edgetpu_examples_comma) uv$(edgetpu_examples_comma) ca-certificates,\
	libedgetpu1$(edgetpu_examples_comma) python3-pycoral$(edgetpu_examples_comma) python3-pil))

edgetpu_examples_SCRIPTS := edgetpu_classify_image edgetpu_detect_image
edgetpu_examples_DATA := edgetpu_inat_bird_model edgetpu_inat_bird_labels \
	edgetpu_parrot edgetpu_ssd_coco_model edgetpu_coco_labels \
	edgetpu_grace_hopper
# Downloaded file name for an sdk.yml entry: the last part of its URL.
edgetpu_examples_file = $(notdir $(subst ",,$(repo_$(1)_url)))

$(eval $(call pkg_dirs,edgetpu_examples,apps/ml))

edgetpu_examples:
	@$(foreach r,$(edgetpu_examples_SCRIPTS) $(edgetpu_examples_DATA),\
		$(call dl_by_wget,$(r),$(call edgetpu_examples_file,$(r)));)
	 $(call fbprint_b,"edgetpu_examples")
	 $(call pkg_prepare_build,edgetpu_examples)
	 files=$(FBDIR)/src/apps/ml/edgetpu_examples/files
	 share=$(edgetpu_examples_PKGROOT)/usr/share/edgetpu-examples
	 install -d $$share/test_data $(edgetpu_examples_PKGROOT)/usr/bin
	 $(foreach r,$(edgetpu_examples_SCRIPTS),\
		cp -f $(FBDIR)/dl/$(call edgetpu_examples_file,$(r)) $(edgetpu_examples_B)/;)
	 $(call patch_apply_simple,$(FBDIR)/patch/edgetpu_examples,$(edgetpu_examples_B))
	 $(foreach r,$(edgetpu_examples_SCRIPTS),\
		install -m 0644 $(edgetpu_examples_B)/$(call edgetpu_examples_file,$(r)) $$share/;)
	 $(foreach r,$(edgetpu_examples_DATA),\
		install -m 0644 $(FBDIR)/dl/$(call edgetpu_examples_file,$(r)) $$share/test_data/;)
	 install -m 0644 $$files/ls_tpu.py $$share/
	 sed 's/@EDGETPU_STACK@/$(edgetpu_examples_STACK)/' $$files/edgetpu-env > $$share/edgetpu-env
	 for f in $(edgetpu_examples_BIN); do
		install -m 0755 $$files/$$f $(edgetpu_examples_PKGROOT)/usr/bin/ || exit 1
	 done
	 $(call fbprint_d,"edgetpu_examples")

# Package the staged files into a Debian .deb using the control dir under
# src/apps/ml/edgetpu_examples/debian, with the stack's Depends filled in.
# build_deb.sh takes the recipe name from the directory name, so the filled-in
# copy is made in a directory also called edgetpu_examples.
edgetpu_examples_deb: edgetpu_examples
	@d=$(edgetpu_examples_B)/deb/edgetpu_examples
	 rm -rf $$d && mkdir -p $$d
	 cp -a $(FBDIR)/src/apps/ml/edgetpu_examples/debian $$d/
	 sed -i 's/@EDGETPU_DEPENDS@/$(edgetpu_examples_DEPENDS)/' $$d/debian/control
	 bash $(FBDIR)/tools/build_deb.sh $$d
