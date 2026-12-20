#!/bin/bash
set -euo pipefail
RFSDIR=$(ls -d ${FS_ROOT}/build_lsdk*/rfs/rootfs_${DISTRIB_VERSION}_debian_${MACHINE} 2>/dev/null | head -1 || true)
[ -z "$RFSDIR" ] && { echo "[ERROR] rootfs not found for board ${MACHINE} under ${FS_ROOT}/build_lsdk*/rfs/"; exit 1; }
echo "[INFO] RFSDIR=$RFSDIR"
cp --remove-destination /etc/resolv.conf $RFSDIR/etc/resolv.conf
PKG=$(printf '%s' "${PKG:-}" | tr ',' ' ' | xargs)
if [ "${PKG,,}" = "none" ]; then
    PKG=""
fi

if [ -n "$PKG" ]; then
    echo "[INFO] Installing packages: $PKG"
    read -r -a _pkgs <<< "$PKG"

    # Mount inside a private mount namespace so the mounts are cleaned up
    # automatically on exit. Prefer -m alone when privileged so full UID/GID
    # mappings remain intact for dpkg/apt-get; fall back to -Ur -m otherwise.
    unshare_opts=(-m --propagation private)
    if ! unshare -m true 2>/dev/null; then
        unshare_opts=(-Ur -m --propagation private)
    fi

    # --rbind is required for /dev and /sys: they contain submounts.
    unshare "${unshare_opts[@]}" -- /bin/bash -c '
        set -e
        rfs="$1"; shift
        mount --bind  /proc "$rfs/proc"
        mount --rbind /sys  "$rfs/sys"
        mount --rbind /dev  "$rfs/dev"

        chroot "$rfs" apt-get update
        chroot "$rfs" apt-get install -y "$@"
        chroot "$rfs" apt-get clean
        chroot "$rfs" /bin/sh -c "rm -rf /var/lib/apt/lists/*"
    ' chroot_install "$RFSDIR" "${_pkgs[@]}"
else
    echo "[INFO] PKG is empty; skipping apt install"
fi
echo "[OK] chroot install done"