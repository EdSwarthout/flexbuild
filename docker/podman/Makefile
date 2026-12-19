.PHONY: build
.ONESHELL:
SHELL := /bin/bash

http_proxy  ?=
https_proxy ?=
no_proxy    ?=

IMAGE_TAG ?= fbpodman:13
# Shared Debian package cache (vnc-desktop-podman convention); used when it exists.
APT_CACHE ?= /var/cache/apt-debian

build:
	@set -e; \
	ARGS=""; \
	if [ -n "$(http_proxy)" ] || [ -n "$(https_proxy)" ]; then \
		if [ -z "$(http_proxy)" ] || [ -z "$(https_proxy)" ]; then \
			echo "Please set BOTH http_proxy and https_proxy!" >&2; exit 1; \
		fi; \
		ARGS+=" --build-arg http_proxy=$(http_proxy) --build-arg https_proxy=$(https_proxy)"; \
	fi; \
	if [ -n "$(no_proxy)" ]; then \
		ARGS+=" --build-arg no_proxy=$(no_proxy)"; \
	fi; \
	if [ -d "$(APT_CACHE)" ] && [ -w "$(APT_CACHE)" ]; then \
		ARGS+=" -v $(APT_CACHE):/var/cache/apt-debian"; \
	fi; \
	podman build --add-host fbdebian:127.0.0.1 --network host $$ARGS -t $(IMAGE_TAG) -f Containerfile .
