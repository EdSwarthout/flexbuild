# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
# pycoral - Coral Python API for Debian's Python 3.13 (ML_EDGETPU_PY313).
#
# pycoral's C++ module (_pywrap_coral) has no build for Python 3.13, so only
# its Python code is packaged: pycoral.adapters (common, classify, detect,
# segment) and pycoral.utils (dataset, edgetpu). patch/pycoral makes
# utils/edgetpu.py use the libedgetpu C API through ctypes and tflite_runtime
# instead of _pywrap_coral. pycoral.learn and pycoral.pipeline need
# _pywrap_coral and are left out.
# Runs on the tflite_runtime module of the tflite recipe, with libedgetpu
# built against the same tree. No compilation; see include/pkgbuild.mk.

pycoral_PY := __init__.py adapters/__init__.py adapters/common.py \
	adapters/classify.py adapters/detect.py adapters/segment.py \
	utils/__init__.py utils/dataset.py utils/edgetpu.py

$(eval $(call pkg_dirs,pycoral,apps/ml))

pycoral:
	@$(call download_repo,pycoral,apps/ml)
	 $(call patch_apply,pycoral,apps/ml)
	 $(call fbprint_b,"pycoral")
	 $(call pkg_prepare_build,pycoral)
	 dst=$(pycoral_PKGROOT)/usr/lib/python3/dist-packages/pycoral
	 for f in $(pycoral_PY); do
		install -D -m 0644 $(pycoral_S)/pycoral/$$f $$dst/$$f || exit 1
	 done
	 install -D -m 0644 $(pycoral_S)/LICENSE \
		$(pycoral_PKGROOT)/usr/share/doc/python3-pycoral/LICENSE
	 $(call fbprint_d,"pycoral")

# Package the staged module into a Debian .deb using the control dir under
# src/apps/ml/pycoral/debian.
pycoral_deb: pycoral
	@bash $(FBDIR)/tools/build_deb.sh $(FBDIR)/src/apps/ml/pycoral
