#!/system/bin/sh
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

mounted_at() { # target -> 0 if our overlayfs is mounted there
  awk -v t="$1" -v tag="$TAG" '
    $5 == t { for (i = 7; i < NF && $i != "-"; i++) {}
              if ($(i+1) == "overlay" && $(i+2) == tag) found = 1 }
    END { exit !found }' "$MOUNTINFO"
}

for target in ${OVERLAY_TARGETS:-/odm/overlay /product/overlay}; do
  if mounted_at "$target"; then
    log "already mounted at $target"
    exit 0
  fi
done

for target in ${OVERLAY_TARGETS:-/odm/overlay /product/overlay}; do
  [ -d "$target" ] || continue
  # shellcheck disable=SC2086  # NS is a command prefix
  if err=$($NS mount -t overlay -o "lowerdir=$SRC:$target" "$TAG" "$target" 2>&1) &&
     mounted_at "$target"; then
    log "mounted $SRC over $target"
    exit 0
  fi
  log "mount over $target failed: $err"
done
log "no overlay folder could be mounted"
exit 1
