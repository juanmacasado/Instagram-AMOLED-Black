#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Mounts the overlay APK over the ROM's overlay folder with overlayfs, in
# init's mount namespace, before zygote starts.
#
# Why not let the root manager mount it: KernelSU unmounts module mounts in
# apps without root access, so Instagram could not open the APK and the
# overlay was registered but never loaded. A mount made here is not in that
# list: every process sees it, like any other preinstalled overlay. Nothing is
# written to a partition; the mount is gone after a reboot.
MODDIR=${MODDIR:-${0%/*}}
SRC="$MODDIR/overlay"
MOUNTINFO=${MOUNTINFO:-/proc/1/mountinfo}
NS=${NS:-"nsenter -t 1 -m --"}
LOG="$MODDIR/mount.log"
TAG=igamoled

log() { echo "$(date '+%F %T' 2>/dev/null) $*" >> "$LOG"; }

# Mount points of our overlayfs. The kernel records the resolved path, which
# differs from the target where /odm or /product is a symlink (OnePlus 7:
# /odm -> /vendor/odm, /product -> /system/product).
our_mounts() {
  awk -v tag="$TAG" '
    { for (i = 7; i < NF && $i != "-"; i++) {}
      if ($(i+1) == "overlay" && $(i+2) == tag) print $5 }' "$MOUNTINFO"
}

existing=$(our_mounts)
if [ -n "$existing" ]; then
  log "already mounted at $existing"
  exit 0
fi

for target in ${OVERLAY_TARGETS:-/odm/overlay /product/overlay}; do
  [ -d "$target" ] || continue
  real=$(readlink -f "$target" 2>/dev/null) || real=$target
  # shellcheck disable=SC2086  # NS is a command prefix
  if ! err=$($NS mount -t overlay -o "lowerdir=$SRC:$target" "$TAG" "$target" 2>&1); then
    log "mount over $target failed: $err"
    continue
  fi
  # Mounted: never try a second folder, or the APK would be listed twice.
  if our_mounts | grep -qxF "$real"; then
    log "mounted $SRC over $target ($real)"
    exit 0
  fi
  log "mounted over $target but not found at $real in $MOUNTINFO"
  exit 1
done
log "no overlay folder could be mounted"
exit 1
