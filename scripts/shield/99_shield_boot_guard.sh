#!/system/bin/sh
# ==============================================================================
# SHIELD TV PRO 2019 (foster/mdarcy) - BOOT GUARD V5 (experimental)
# Anti skip_initramfs -> want_initramfs (Magisk issue #8297)
# Modes: --check (read-only, default) | --repair (one-shot, explicit)
# No daemon, no polling, no shutdown/early restore, no addon.d global patch.
# Install OUTSIDE /data/adb/service.d (single launcher: shield_boot_guard.rc),
# e.g. /data/adb/boot_guard/99_shield_boot_guard.sh
# Prepared with AI assistance and tested by me. / Prepare avec l'aide d'une IA
# et teste par moi-meme. Hardware validation still required (see README).
# ==============================================================================

# --- Test hooks (simulation only; unset on device) ---
# BG_DEVICE, BG_BOOT_BLOCK, BG_MAGISK_DIR, BG_SAFE_DIR, BG_LOG_FILE,
# BG_FINGERPRINT, BG_PARTITION_SIZE, BG_SKIP_ROOT_CHECK
DEVICE="${BG_DEVICE:-$(getprop ro.product.device 2>/dev/null)}"
FINGERPRINT="${BG_FINGERPRINT:-$(getprop ro.build.fingerprint 2>/dev/null)}"
MAGISK_DIR="${BG_MAGISK_DIR:-/data/adb/magisk}"
SAFE_DIR="${BG_SAFE_DIR:-/data/adb/boot_guard}"
LOG_FILE="${BG_LOG_FILE:-$SAFE_DIR/boot_guard.log}"
LOCK_DIR="$SAFE_DIR/.lock"
SKIP_HEX="736B69705F696E697472616D667300"
WANT_HEX="77616E745F696E697472616D667300"
MODE="${1:---check}"

log_msg() {
    msg="[$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)] $1"
    echo "$msg"
    [ -d "$SAFE_DIR" ] && echo "$msg" >> "$LOG_FILE" 2>/dev/null
}
die() { log_msg "ERROR: $1"; exit "${2:-1}"; }

rotate_log() {
    [ -f "$LOG_FILE" ] || return 0
    size=$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)
    if [ "$size" -gt 262144 ] 2>/dev/null; then
        mv -f "$LOG_FILE" "$LOG_FILE.1" 2>/dev/null
    fi
}

# --- Strict device identification (fail closed) ---
case "$DEVICE" in
    foster|mdarcy) ;;
    *) die "unsupported device '${DEVICE:-unknown}' (expected foster/mdarcy); refusing" 3 ;;
esac

if [ -n "${BG_BOOT_BLOCK:-}" ]; then
    BOOT_BLOCK="$BG_BOOT_BLOCK"
elif [ -b "/dev/block/platform/sdhci-tegra.3/by-name/LNX" ]; then
    BOOT_BLOCK="/dev/block/platform/sdhci-tegra.3/by-name/LNX"
elif [ -b "/dev/block/by-name/LNX" ]; then
    BOOT_BLOCK="/dev/block/by-name/LNX"
else
    die "LNX partition not found; refusing" 3
fi
[ -e "$BOOT_BLOCK" ] || die "boot block $BOOT_BLOCK does not exist" 3
# LNX is a Tegra alias: if by-name/boot also exists it must resolve to the
# same block device, otherwise refuse rather than guess (research 2026-12-23).
if [ -z "${BG_BOOT_BLOCK:-}" ] && [ -b /dev/block/by-name/boot ]; then
    boot_real=$(readlink -f /dev/block/by-name/boot 2>/dev/null)
    lnx_real=$(readlink -f "$BOOT_BLOCK" 2>/dev/null)
    if [ -n "$boot_real" ] && [ -n "$lnx_real" ] && [ "$boot_real" != "$lnx_real" ]; then
        die "by-name/boot ($boot_real) != LNX ($lnx_real); refusing to guess target" 3
    fi
fi

partition_size() {
    if [ -n "${BG_PARTITION_SIZE:-}" ]; then echo "$BG_PARTITION_SIZE"; return 0; fi
    if command -v blockdev >/dev/null 2>&1; then
        blockdev --getsize64 "$BOOT_BLOCK" 2>/dev/null && return 0
    fi
    wc -c < "$BOOT_BLOCK" 2>/dev/null
}
PART_SIZE=$(partition_size)
case "$PART_SIZE" in ''|*[!0-9]*) die "cannot determine LNX partition size" 4 ;; esac
[ "$PART_SIZE" -gt 0 ] || die "LNX partition size is 0" 4

MB_BIN="$MAGISK_DIR/magiskboot"
[ -x "$MB_BIN" ] || die "magiskboot not found/executable at $MB_BIN" 4

sha256_of() { sha256sum "$1" 2>/dev/null | cut -d' ' -f1; }
file_size() { wc -c < "$1" 2>/dev/null | tr -d ' '; }

# Inspect current boot init in a temp dir. Sets INIT_STATE=want|skip|unknown
# Read-only with respect to the device partitions.
inspect_boot() {
    work="$1"
    mkdir -p "$work" || return 1
    dd if="$BOOT_BLOCK" of="$work/current_boot.img" bs=1048576 2>/dev/null \
        || return 1
    ( cd "$work" && "$MB_BIN" unpack current_boot.img >/dev/null 2>&1 ) || return 1
    [ -f "$work/ramdisk.cpio" ] || return 1
    ( cd "$work" && "$MB_BIN" cpio ramdisk.cpio "extract init init.bin" >/dev/null 2>&1 ) \
        || return 1
    [ -s "$work/init.bin" ] || return 1
    # init may be compressed; try decompress, keep original on failure
    if ( cd "$work" && "$MB_BIN" decompress init.bin init.raw >/dev/null 2>&1 ) \
        && [ -s "$work/init.raw" ]; then
        mv -f "$work/init.raw" "$work/init.bin"
    fi
    if grep -aq "skip_initramfs" "$work/init.bin" 2>/dev/null; then
        INIT_STATE="skip"
    elif grep -aq "want_initramfs" "$work/init.bin" 2>/dev/null; then
        INIT_STATE="want"
    else
        INIT_STATE="unknown"
    fi
    return 0
}

check_magiskinit() {
    # Sets MI_STATE=want|skip|missing|unknown (read-only)
    if [ ! -f "$MAGISK_DIR/magiskinit" ]; then MI_STATE="missing"; return 0; fi
    if grep -aq "skip_initramfs" "$MAGISK_DIR/magiskinit" 2>/dev/null; then
        MI_STATE="skip"
    elif grep -aq "want_initramfs" "$MAGISK_DIR/magiskinit" 2>/dev/null; then
        MI_STATE="want"
    else
        MI_STATE="unknown"
    fi
}

do_check() {
    check_magiskinit
    # Temp base: $TMPDIR, else Android /data/local/tmp, else /tmp (CI/desktop).
    # Without this fallback --check is uninspectable (rc 11) off-device.
    tmp_base="${TMPDIR:-}"
    [ -n "$tmp_base" ] && [ -d "$tmp_base" ] && [ -w "$tmp_base" ] || tmp_base=""
    if [ -z "$tmp_base" ]; then
        if [ -d /data/local/tmp ] && [ -w /data/local/tmp ]; then
            tmp_base="/data/local/tmp"
        else
            tmp_base="/tmp"
        fi
    fi
    tmp="$tmp_base/boot_guard_check.$$"
    rm -rf "$tmp"
    if inspect_boot "$tmp"; then
        log_msg "CHECK device=$DEVICE fingerprint=$FINGERPRINT boot_init=$INIT_STATE magiskinit=$MI_STATE lnx_size=$PART_SIZE"
        rm -rf "$tmp"
        [ "$INIT_STATE" = "want" ] && [ "$MI_STATE" != "skip" ] && return 0
        [ "$INIT_STATE" = "skip" ] && return 10
        return 11
    fi
    rm -rf "$tmp"
    log_msg "CHECK device=$DEVICE boot_init=uninspectable magiskinit=$MI_STATE"
    return 11
}

acquire_lock() {
    mkdir -p "$SAFE_DIR" || die "cannot create $SAFE_DIR" 4
    if mkdir "$LOCK_DIR" 2>/dev/null; then
        echo "$$ $(date +%s 2>/dev/null)" > "$LOCK_DIR/owner"
        return 0
    fi
    # Recoverable stale lock: owner dead or older than 1 hour
    owner_pid=""; owner_ts=""
    [ -f "$LOCK_DIR/owner" ] && read -r owner_pid owner_ts < "$LOCK_DIR/owner"
    now=$(date +%s 2>/dev/null || echo 0)
    stale=0
    case "$owner_pid" in ''|*[!0-9]*) stale=1 ;;
        *) kill -0 "$owner_pid" 2>/dev/null || stale=1 ;;
    esac
    case "$owner_ts" in ''|*[!0-9]*) stale=1 ;;
        *) [ $((now - owner_ts)) -gt 3600 ] && stale=1 ;;
    esac
    if [ "$stale" = "1" ]; then
        log_msg "removing stale lock (pid=${owner_pid:-?})"
        rm -rf "$LOCK_DIR"
        mkdir "$LOCK_DIR" 2>/dev/null || die "cannot acquire lock" 5
        echo "$$ $(date +%s 2>/dev/null)" > "$LOCK_DIR/owner"
        return 0
    fi
    die "another boot_guard instance is running (pid=$owner_pid)" 5
}
release_lock() { rm -rf "$LOCK_DIR"; }

do_repair() {
    if [ -z "${BG_SKIP_ROOT_CHECK:-}" ] && [ "$(id -u 2>/dev/null)" != "0" ]; then
        die "--repair requires root (uid 0); no silent su fallback" 6
    fi
    acquire_lock
    trap 'release_lock' EXIT INT TERM
    rotate_log
    work="$SAFE_DIR/work.$$"
    rm -rf "$work"; mkdir -p "$work" || die "cannot create work dir" 4

    inspect_boot "$work" || { rm -rf "$work"; die "cannot inspect current boot image; nothing written" 7; }
    check_magiskinit
    log_msg "REPAIR start device=$DEVICE boot_init=$INIT_STATE magiskinit=$MI_STATE fingerprint=$FINGERPRINT"

    # 1) Targeted preemptive patch of staged magiskinit only (with backup)
    if [ "$MI_STATE" = "skip" ]; then
        cp -f "$MAGISK_DIR/magiskinit" "$SAFE_DIR/magiskinit.bak" \
            || { rm -rf "$work"; die "cannot backup magiskinit" 7; }
        "$MB_BIN" hexpatch "$MAGISK_DIR/magiskinit" "$SKIP_HEX" "$WANT_HEX" >/dev/null 2>&1 \
            || { cp -f "$SAFE_DIR/magiskinit.bak" "$MAGISK_DIR/magiskinit"; rm -rf "$work"; die "hexpatch magiskinit failed; restored backup" 7; }
        check_magiskinit
        [ "$MI_STATE" = "want" ] || { cp -f "$SAFE_DIR/magiskinit.bak" "$MAGISK_DIR/magiskinit"; rm -rf "$work"; die "magiskinit still not want_initramfs after patch; restored backup" 7; }
        chmod 755 "$MAGISK_DIR/magiskinit" 2>/dev/null
        log_msg "magiskinit patched skip->want (backup: $SAFE_DIR/magiskinit.bak)"
    fi

    if [ "$INIT_STATE" = "want" ]; then
        log_msg "boot init already want_initramfs; LNX untouched"
        rm -rf "$work"; release_lock; trap - EXIT INT TERM; return 0
    fi
    if [ "$INIT_STATE" != "skip" ]; then
        rm -rf "$work"
        die "boot init state '$INIT_STATE' is not proven skip_initramfs; refusing to write LNX" 8
    fi

    # 2) Full backup of current LNX, verified, tied to this fingerprint
    backup="$SAFE_DIR/lnx_backup_$(date +%Y%m%d%H%M%S 2>/dev/null).img"
    dd if="$BOOT_BLOCK" of="$backup" bs=1048576 conv=fsync 2>/dev/null \
        || { rm -rf "$work"; die "LNX backup failed; nothing written" 7; }
    [ "$(file_size "$backup")" = "$PART_SIZE" ] \
        || { rm -rf "$work"; die "LNX backup size mismatch; nothing written" 7; }
    backup_sha=$(sha256_of "$backup")
    [ -n "$backup_sha" ] || { rm -rf "$work"; die "cannot hash LNX backup" 7; }
    echo "device=$DEVICE fingerprint=$FINGERPRINT sha256=$backup_sha size=$PART_SIZE" \
        > "$backup.manifest"
    sync

    # 3) Hexpatch the extracted current init only (never a cached binary)
    "$MB_BIN" hexpatch "$work/init.bin" "$SKIP_HEX" "$WANT_HEX" >/dev/null 2>&1 \
        || { rm -rf "$work"; die "hexpatch init failed; LNX untouched" 7; }
    grep -aq "want_initramfs" "$work/init.bin" && ! grep -aq "skip_initramfs" "$work/init.bin" \
        || { rm -rf "$work"; die "init verification failed after hexpatch; LNX untouched" 7; }
    ( cd "$work" && "$MB_BIN" cpio ramdisk.cpio "add 0750 init init.bin" >/dev/null 2>&1 ) \
        || { rm -rf "$work"; die "cpio add init failed; LNX untouched" 7; }
    ( cd "$work" && "$MB_BIN" repack current_boot.img staging_boot.img >/dev/null 2>&1 ) \
        || { rm -rf "$work"; die "repack failed; LNX untouched" 7; }
    new_size=$(file_size "$work/staging_boot.img")
    case "$new_size" in ''|*[!0-9]*) rm -rf "$work"; die "cannot size staging image" 7 ;; esac
    if [ "$new_size" -le 0 ] || [ "$new_size" -gt "$PART_SIZE" ]; then
        rm -rf "$work"; die "staging image size $new_size does not fit LNX ($PART_SIZE); LNX untouched" 7
    fi

    # 4) Verify staging image by reopening it before any write
    verify="$work/verify"; mkdir -p "$verify"
    cp -f "$work/staging_boot.img" "$verify/staging_boot.img"
    ( cd "$verify" && "$MB_BIN" unpack staging_boot.img >/dev/null 2>&1 \
        && "$MB_BIN" cpio ramdisk.cpio "extract init init.bin" >/dev/null 2>&1 ) \
        || { rm -rf "$work"; die "staging image reopen failed; LNX untouched" 7; }
    if ( cd "$verify" && "$MB_BIN" decompress init.bin init.raw >/dev/null 2>&1 ) \
        && [ -s "$verify/init.raw" ]; then mv -f "$verify/init.raw" "$verify/init.bin"; fi
    grep -aq "want_initramfs" "$verify/init.bin" && ! grep -aq "skip_initramfs" "$verify/init.bin" \
        || { rm -rf "$work"; die "staging init verification failed; LNX untouched" 7; }
    staging_sha=$(sha256_of "$work/staging_boot.img")

    # 5) Write, then re-read exactly new_size bytes and compare
    dd if="$work/staging_boot.img" of="$BOOT_BLOCK" bs=1048576 conv=fsync 2>/dev/null \
        || { rm -rf "$work"; die "dd to LNX failed; restore manually from $backup if needed" 9; }
    sync
    reread_sha=$(head -c "$new_size" "$BOOT_BLOCK" 2>/dev/null | sha256sum | cut -d' ' -f1)
    if [ "$reread_sha" != "$staging_sha" ]; then
        log_msg "ERROR: LNX re-read mismatch; restoring same-session backup $backup"
        dd if="$backup" of="$BOOT_BLOCK" bs=1048576 conv=fsync 2>/dev/null; sync
        rm -rf "$work"; die "write verification failed; backup restore attempted" 9
    fi
    echo "device=$DEVICE fingerprint=$FINGERPRINT image_sha256=$staging_sha image_size=$new_size backup=$backup state=CLEAN" \
        > "$SAFE_DIR/state.manifest"
    sync
    log_msg "REPAIR OK: LNX patched and verified (sha256=$staging_sha size=$new_size backup=$backup)"
    rm -rf "$work"
    release_lock; trap - EXIT INT TERM
    return 0
}

case "$MODE" in
    --check)  do_check; exit $? ;;
    --repair) do_repair; exit $? ;;
    *) echo "Usage: $0 [--check|--repair]" >&2; exit 2 ;;
esac
