#!/system/bin/sh
# ==============================================================================
# STAGE MAGISK OTA V5 - prepare /system/addon.d/magisk_stage atomically
# Targets: foster/mdarcy (Shield, LNX), nicepool/nicepool_rtk (Freebox, boot)
# Official Magisk only. Refuses Lygisk (it ships its own addon.d survival).
# Run as root under Android after Magisk install/update, then review
# device.conf before any OTA. Experimental: hardware validation required.
# Test hooks: BG_DEVICE, BG_MAGISK_DIR, BG_SYSTEM_DIR, BG_SKIP_ROOT_CHECK,
#             BG_LYGISK_DETECTED, BG_FINGERPRINT, BG_BOOT_BLOCK
# ==============================================================================

DEVICE="${BG_DEVICE:-$(getprop ro.product.device 2>/dev/null)}"
FINGERPRINT="${BG_FINGERPRINT:-$(getprop ro.build.fingerprint 2>/dev/null)}"
MAGISK_DIR="${BG_MAGISK_DIR:-/data/adb/magisk}"
SYSTEM_DIR="${BG_SYSTEM_DIR:-/system}"
ADDOND_DIR="$SYSTEM_DIR/addon.d"
STAGE_DIR="$ADDOND_DIR/magisk_stage"
SKIP_HEX="736B69705F696E697472616D667300"
WANT_HEX="77616E745F696E697472616D667300"
REQUIRED="magiskboot magiskinit magisk init-ld magiskpolicy busybox boot_patch.sh util_functions.sh addon.d.sh"
OPTIONAL="magisk32 stub.apk"

die() { echo "ERROR: $1" >&2; exit "${2:-1}"; }

case "$DEVICE" in
    foster|mdarcy) BOOT_NAME="LNX"; IS_TEGRA=1 ;;
    nicepool|nicepool_rtk) BOOT_NAME="boot"; IS_TEGRA=0 ;;
    *) die "unsupported device '${DEVICE:-unknown}'; refusing" 3 ;;
esac

if [ -z "${BG_SKIP_ROOT_CHECK:-}" ] && [ "$(id -u 2>/dev/null)" != "0" ]; then
    die "run as root (adb root or su -c); no silent fallback" 6
fi

# --- Lygisk detection: refuse duplicate addon.d survival ---
lygisk=0
[ -n "${BG_LYGISK_DETECTED:-}" ] && lygisk=1
for f in "$MAGISK_DIR/addon.d.sh" "$MAGISK_DIR/util_functions.sh"; do
    [ -f "$f" ] && grep -aqi "lygisk" "$f" 2>/dev/null && lygisk=1
done
if command -v magisk >/dev/null 2>&1; then
    magisk -v 2>/dev/null | grep -qi "lygisk" && lygisk=1
fi
if command -v pm >/dev/null 2>&1; then
    pm list packages 2>/dev/null | grep -qi "lygisk\|programminghoch10" && lygisk=1
fi
# Autonomous payload already in addon.d (Lygisk-style) also counts:
# a 99-magisk.sh that is not a plain trampoline to /data, or loose Magisk
# binaries directly under addon.d, must not be overwritten.
if [ -f "$ADDOND_DIR/99-magisk.sh" ] && grep -aqi "lygisk" "$ADDOND_DIR/99-magisk.sh" 2>/dev/null \
   && ! grep -aq "ADDON.D OTA SURVIVAL V5" "$ADDOND_DIR/99-magisk.sh" 2>/dev/null; then
    lygisk=1
fi
for f in magiskboot magiskinit boot_patch.sh; do
    [ -f "$ADDOND_DIR/$f" ] && lygisk=1
done
[ "$lygisk" = "1" ] && die "Lygisk detected: it already provides OTA survival; refusing to stage duplicate 99-magisk" 10

# --- Completeness before touching /system ---
for f in $REQUIRED; do
    [ -f "$MAGISK_DIR/$f" ] || die "required Magisk file missing: $MAGISK_DIR/$f" 4
done
[ -x "$MAGISK_DIR/magiskboot" ] || die "magiskboot not executable" 4
MAGISK_VER=""
command -v magisk >/dev/null 2>&1 && MAGISK_VER=$(magisk -v 2>/dev/null)
[ -n "$MAGISK_VER" ] || MAGISK_VER="unknown"

# --- Capture flags via official get_flags when possible ---
# boot_patch.sh does not call get_flags itself; the app/addon.d do.
KEEPVERITY=""; KEEPFORCEENCRYPT=""; PATCHVBMETAFLAG=""; RECOVERYMODE=""; LEGACYSAR=""
if [ -z "${BG_SKIP_GET_FLAGS:-}" ]; then
    ui_print() { echo "$1"; }
    # Read by the sourced util_functions.sh / get_flags below
    BOOTMODE=true
    SYSTEM_ROOT=false
    [ -f /system/init ] || [ -L /system/init ] && SYSTEM_ROOT=true
    export BOOTMODE SYSTEM_ROOT
    # shellcheck disable=SC1091
    if . "$MAGISK_DIR/util_functions.sh" 2>/dev/null && command -v get_flags >/dev/null 2>&1; then
        get_flags >/dev/null 2>&1
    fi
fi
# Fail closed: unknown flags must be reviewed in device.conf, not guessed.
# We still stage, but mark FLAGS_VALIDATED=0; 99-magisk.sh refuses OTA
# patching until a human sets FLAGS_VALIDATED=1 after checking values.
flags_validated=1
for v in "$KEEPVERITY" "$KEEPFORCEENCRYPT" "$PATCHVBMETAFLAG" "$RECOVERYMODE"; do
    case "$v" in true|false) ;; *) flags_validated=0 ;; esac
done
[ -n "$LEGACYSAR" ] || LEGACYSAR=false

# --- Remount handling: remember previous state, verify success ---
was_rw=0
grep -q " $SYSTEM_DIR .* rw[, ]" /proc/mounts 2>/dev/null && was_rw=1
remounted=0
if [ -z "${BG_SKIP_REMOUNT:-}" ] && [ "$was_rw" = "0" ]; then
    mount -o rw,remount "$SYSTEM_DIR" 2>/dev/null || mount -o rw,remount / 2>/dev/null \
        || die "cannot remount $SYSTEM_DIR rw; nothing staged" 7
    remounted=1
fi
restore_mount() {
    if [ "$remounted" = "1" ]; then
        mount -o ro,remount "$SYSTEM_DIR" 2>/dev/null || mount -o ro,remount / 2>/dev/null
    fi
}
trap 'restore_mount' EXIT INT TERM

mkdir -p "$ADDOND_DIR" || die "cannot create $ADDOND_DIR" 7
TMP_STAGE="$ADDOND_DIR/.magisk_stage.tmp.$$"
OLD_STAGE="$ADDOND_DIR/.magisk_stage.old.$$"
rm -rf "$TMP_STAGE" "$OLD_STAGE"
mkdir -p "$TMP_STAGE" || die "cannot create temp stage" 7

for f in $REQUIRED $OPTIONAL; do
    if [ -f "$MAGISK_DIR/$f" ]; then
        cp -f "$MAGISK_DIR/$f" "$TMP_STAGE/$f" || { rm -rf "$TMP_STAGE"; die "copy failed: $f" 7; }
    fi
done
chmod 755 "$TMP_STAGE"/* 2>/dev/null

if [ "$IS_TEGRA" = "1" ]; then
    if grep -aq "skip_initramfs" "$TMP_STAGE/magiskinit" 2>/dev/null; then
        "$TMP_STAGE/magiskboot" hexpatch "$TMP_STAGE/magiskinit" "$SKIP_HEX" "$WANT_HEX" >/dev/null 2>&1 \
            || { rm -rf "$TMP_STAGE"; die "hexpatch staged magiskinit failed" 7; }
    fi
    grep -aq "want_initramfs" "$TMP_STAGE/magiskinit" 2>/dev/null \
        && ! grep -aq "skip_initramfs" "$TMP_STAGE/magiskinit" 2>/dev/null \
        || { rm -rf "$TMP_STAGE"; die "staged magiskinit verification failed" 7; }
fi

cat > "$TMP_STAGE/device.conf" <<EOF
DEVICE=$DEVICE
BOOT_NAME=$BOOT_NAME
IS_TEGRA=$IS_TEGRA
FINGERPRINT=$FINGERPRINT
MAGISK_VER=$MAGISK_VER
KEEPVERITY=$KEEPVERITY
KEEPFORCEENCRYPT=$KEEPFORCEENCRYPT
PATCHVBMETAFLAG=$PATCHVBMETAFLAG
RECOVERYMODE=$RECOVERYMODE
LEGACYSAR=$LEGACYSAR
FLAGS_VALIDATED=$flags_validated
STAGED_AT=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)
EOF

# Manifest over staged payload (excluding manifest itself)
( cd "$TMP_STAGE" && for f in $REQUIRED $OPTIONAL device.conf; do
      [ -f "$f" ] && sha256sum "$f"
  done > manifest.sha256 ) || { rm -rf "$TMP_STAGE"; die "manifest generation failed" 7; }
( cd "$TMP_STAGE" && sha256sum -c manifest.sha256 >/dev/null 2>&1 ) \
    || { rm -rf "$TMP_STAGE"; die "manifest verification failed" 7; }
sync

# Atomic-ish swap with rollback
if [ -d "$STAGE_DIR" ]; then
    mv "$STAGE_DIR" "$OLD_STAGE" || { rm -rf "$TMP_STAGE"; die "cannot move old stage aside" 7; }
fi
if ! mv "$TMP_STAGE" "$STAGE_DIR"; then
    [ -d "$OLD_STAGE" ] && mv "$OLD_STAGE" "$STAGE_DIR"
    die "stage swap failed; old stage restored" 7
fi
sync
( cd "$STAGE_DIR" && sha256sum -c manifest.sha256 >/dev/null 2>&1 ) \
    || { rm -rf "$STAGE_DIR"; [ -d "$OLD_STAGE" ] && mv "$OLD_STAGE" "$STAGE_DIR"; sync; die "post-swap verification failed; old stage restored" 7; }
rm -rf "$OLD_STAGE"
command -v restorecon >/dev/null 2>&1 && restorecon -R "$STAGE_DIR" 2>/dev/null
sync
restore_mount
trap - EXIT INT TERM

echo "[OK] Stage ready: $STAGE_DIR device=$DEVICE boot=$BOOT_NAME magisk=$MAGISK_VER flags_validated=$flags_validated"
[ "$flags_validated" = "1" ] || echo "WARNING: review $STAGE_DIR/device.conf and set FLAGS_VALIDATED=1 only after checking flags for this device."
