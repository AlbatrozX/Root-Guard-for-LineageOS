#!/sbin/sh
# ADDOND_VERSION=2
# ==============================================================================
# ADDON.D OTA SURVIVAL V5 - official Magisk only (no fork), FBE-safe staging
# Targets: foster/mdarcy (LNX + want_initramfs), nicepool/nicepool_rtk (boot)
# Do NOT install with Lygisk (duplicate survival mechanism).
# Fail closed: unknown device, A/B slot, init_boot, unvalidated flags,
# incomplete/corrupt stage, or unverifiable image => no flash.
# Experimental: hardware OTA validation required per device (see README).
# Test hooks: BG_DEVICE, BG_BOOT_BLOCK, BG_S, BG_C, BG_TMP, BG_SKIP_BACKUPTOOL
# ==============================================================================

S="${BG_S:-$S}"
C="${BG_C:-$C}"
TMPD="${BG_TMP:-/tmp}"
STAGE_REL="addon.d/magisk_stage"
WORK_DIR="$TMPD/magisk_ota_work"
CONFIG_ORIG="$TMPD/boot_guard_config.orig"
SKIP_HEX="736B69705F696E697472616D667300"
WANT_HEX="77616E745F696E697472616D667300"
PHASE="$1"

log_msg() {
    echo "[99-magisk V5] $1"
    if [ -n "$S" ] && [ -d "$S/$STAGE_REL" ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)] $PHASE $1" \
            >> "$S/$STAGE_REL/ota.log" 2>/dev/null
    fi
}
die() { log_msg "ERROR: $1"; exit "${2:-1}"; }

# backuptool functions are mandatory in recovery phases
case "$PHASE" in
    pre-backup|backup|post-backup|pre-restore|restore|post-restore)
        if [ -z "${BG_SKIP_BACKUPTOOL:-}" ]; then
            if [ -f /tmp/backuptool.functions ]; then
                # shellcheck disable=SC1091
                . /tmp/backuptool.functions
            elif [ -f /postinstall/tmp/backuptool.functions ]; then
                # shellcheck disable=SC1091
                . /postinstall/tmp/backuptool.functions
            else
                die "backuptool.functions not found; refusing" 4
            fi
        fi
        ;;
esac
[ -n "$S" ] || S="/system"
[ -n "$C" ] || C="/tmp/backupdir"

detect_device() {
    DEVICE="${BG_DEVICE:-$(getprop ro.product.device 2>/dev/null)}"
    [ -n "$DEVICE" ] || DEVICE="$(getprop ro.build.product 2>/dev/null)"
    case "$DEVICE" in
        foster|mdarcy) BOOT_NAME="LNX"; IS_TEGRA=1 ;;
        nicepool|nicepool_rtk) BOOT_NAME="boot"; IS_TEGRA=0 ;;
        *) die "unsupported/unknown device '${DEVICE:-}'; refusing" 3 ;;
    esac
    SLOT="$(getprop ro.boot.slot_suffix 2>/dev/null)"
    [ -z "$SLOT" ] || die "A/B slot '$SLOT' detected; targets are A-only, refusing" 3
    if [ -b /dev/block/by-name/init_boot ] || [ -b /dev/block/by-name/init_boot_a ]; then
        die "init_boot partition present; not supported by V5, refusing" 3
    fi
    if [ -n "${BG_BOOT_BLOCK:-}" ]; then
        BOOT_BLOCK="$BG_BOOT_BLOCK"
    elif [ "$IS_TEGRA" = "1" ] && [ -b /dev/block/platform/sdhci-tegra.3/by-name/LNX ]; then
        BOOT_BLOCK="/dev/block/platform/sdhci-tegra.3/by-name/LNX"
        if [ -b /dev/block/by-name/boot ]; then
            [ "$(readlink -f /dev/block/by-name/boot 2>/dev/null)" = "$(readlink -f "$BOOT_BLOCK" 2>/dev/null)" ] \
                || die "by-name/boot and LNX resolve differently; refusing" 3
        fi
    elif [ -b "/dev/block/by-name/$BOOT_NAME" ]; then
        BOOT_BLOCK="/dev/block/by-name/$BOOT_NAME"
    else
        die "boot partition $BOOT_NAME not found" 3
    fi
}

load_conf() {
    conf="$S/$STAGE_REL/device.conf"
    [ -f "$conf" ] || die "device.conf missing in stage; run stage_magisk_ota.sh first" 4
    # Parse KEY=VALUE without sourcing (no code execution from conf)
    CONF_DEVICE=""; CONF_BOOT=""; FLAGS_VALIDATED=""
    KEEPVERITY=""; KEEPFORCEENCRYPT=""; PATCHVBMETAFLAG=""; RECOVERYMODE=""; LEGACYSAR=""
    while IFS='=' read -r k v; do
        case "$k" in
            DEVICE) CONF_DEVICE="$v" ;;
            BOOT_NAME) CONF_BOOT="$v" ;;
            KEEPVERITY) KEEPVERITY="$v" ;;
            KEEPFORCEENCRYPT) KEEPFORCEENCRYPT="$v" ;;
            PATCHVBMETAFLAG) PATCHVBMETAFLAG="$v" ;;
            RECOVERYMODE) RECOVERYMODE="$v" ;;
            LEGACYSAR) LEGACYSAR="$v" ;;
            FLAGS_VALIDATED) FLAGS_VALIDATED="$v" ;;
        esac
    done < "$conf"
    [ "$CONF_DEVICE" = "$DEVICE" ] || die "stage device '$CONF_DEVICE' != current '$DEVICE'" 4
    [ "$CONF_BOOT" = "$BOOT_NAME" ] || die "stage boot '$CONF_BOOT' != expected '$BOOT_NAME'" 4
    [ "$FLAGS_VALIDATED" = "1" ] || die "flags not validated in device.conf; refusing OTA patch" 4
    for v in "$KEEPVERITY" "$KEEPFORCEENCRYPT" "$PATCHVBMETAFLAG" "$RECOVERYMODE" "$LEGACYSAR"; do
        case "$v" in true|false) ;; *) die "invalid flag value '$v' in device.conf" 4 ;; esac
    done
}

verify_stage() {
    stage="$S/$STAGE_REL"
    [ -d "$stage" ] || die "stage dir missing: $stage" 4
    for f in magiskboot magiskinit magisk init-ld magiskpolicy busybox \
             boot_patch.sh util_functions.sh addon.d.sh device.conf manifest.sha256; do
        [ -f "$stage/$f" ] || die "stage incomplete: missing $f" 4
    done
    ( cd "$stage" && sha256sum -c manifest.sha256 >/dev/null 2>&1 ) \
        || die "stage manifest verification failed" 4
}

list_files() {
cat <<EOF
etc/init/shield_boot_guard.rc
addon.d/magisk_stage/magiskboot
addon.d/magisk_stage/magiskinit
addon.d/magisk_stage/magisk
addon.d/magisk_stage/magisk32
addon.d/magisk_stage/init-ld
addon.d/magisk_stage/magiskpolicy
addon.d/magisk_stage/busybox
addon.d/magisk_stage/boot_patch.sh
addon.d/magisk_stage/util_functions.sh
addon.d/magisk_stage/addon.d.sh
addon.d/magisk_stage/stub.apk
addon.d/magisk_stage/device.conf
addon.d/magisk_stage/manifest.sha256
addon.d/magisk_stage/config.orig
EOF
}

partition_size() {
    if [ -n "${BG_PARTITION_SIZE:-}" ]; then echo "$BG_PARTITION_SIZE"; return 0; fi
    if command -v blockdev >/dev/null 2>&1; then
        blockdev --getsize64 "$BOOT_BLOCK" 2>/dev/null && return 0
    fi
    wc -c < "$BOOT_BLOCK" 2>/dev/null
}
file_size() { wc -c < "$1" 2>/dev/null | tr -d ' '; }

case "$PHASE" in
  pre-backup)
    detect_device; load_conf; verify_stage
    stage="$S/$STAGE_REL"
    work="$TMPD/magisk_prebackup.$$"; rm -rf "$work"; mkdir -p "$work" || die "cannot create work dir" 7
    # Preserve PREINITDEVICE from the pre-OTA boot image (official method)
    if ( cd "$work" && "$stage/magiskboot" unpack "$BOOT_BLOCK" >/dev/null 2>&1 \
        && "$stage/magiskboot" cpio ramdisk.cpio "extract .backup/.magisk config.orig" >/dev/null 2>&1 ) \
        && [ -f "$work/config.orig" ]; then
        cp -f "$work/config.orig" "$CONFIG_ORIG" || die "cannot save config.orig" 7
        cp -f "$work/config.orig" "$stage/config.orig" 2>/dev/null
        log_msg "PREINITDEVICE config preserved"
    else
        log_msg "WARNING: no .backup/.magisk in current boot; PREINITDEVICE will be auto-detected"
        rm -f "$CONFIG_ORIG"
    fi
    rm -rf "$work"
    ;;
  backup)
    list_files | while read -r FILE DUMMY; do
      [ -n "$FILE" ] && [ -f "$S/$FILE" ] && backup_file "$S/$FILE"
    done
    ;;
  restore)
    list_files | while read -r FILE REPLACEMENT; do
      R=""
      [ -n "$REPLACEMENT" ] && R="$S/$REPLACEMENT"
      [ -f "$C/$S/$FILE" ] && restore_file "$S/$FILE" "$R"
    done
    ;;
  post-backup|pre-restore)
    ;;
  post-restore)
    detect_device; load_conf; verify_stage
    stage="$S/$STAGE_REL"
    part_size=$(partition_size)
    case "$part_size" in ''|*[!0-9]*) die "cannot determine partition size" 4 ;; esac

    rm -rf "$WORK_DIR"; mkdir -p "$WORK_DIR" || die "cannot create work dir" 7
    cp -af "$stage/." "$WORK_DIR/" || die "cannot copy stage to work dir" 7
    chmod 755 "$WORK_DIR"/* 2>/dev/null
    cd "$WORK_DIR" || die "cannot cd work dir" 7

    if [ "$IS_TEGRA" = "1" ]; then
        if grep -aq "skip_initramfs" ./magiskinit 2>/dev/null; then
            ./magiskboot hexpatch ./magiskinit "$SKIP_HEX" "$WANT_HEX" >/dev/null 2>&1 \
                || die "hexpatch magiskinit failed; boot untouched" 7
        fi
        grep -aq "want_initramfs" ./magiskinit && ! grep -aq "skip_initramfs" ./magiskinit \
            || die "magiskinit verification failed; boot untouched" 7
    fi

    # Stock boot backup: /cache if writable, else hash only (avoid bloating addon.d)
    dd if="$BOOT_BLOCK" of=stock_boot.img bs=1048576 conv=fsync 2>/dev/null \
        || die "cannot read stock boot; boot untouched" 7
    stock_sha=$(sha256sum stock_boot.img | cut -d' ' -f1)
    log_msg "stock boot sha256=$stock_sha size=$(file_size stock_boot.img)"
    if [ -d /cache ] && cp -f stock_boot.img /cache/magisk_stock_boot.img 2>/dev/null; then
        sync; log_msg "stock boot saved to /cache/magisk_stock_boot.img"
    else
        log_msg "WARNING: /cache not writable; stock boot kept only in work dir (lost on reboot)"
    fi

    PREINITDEVICE=""
    cfg=""
    [ -f "$CONFIG_ORIG" ] && cfg="$CONFIG_ORIG"
    [ -z "$cfg" ] && [ -f "$stage/config.orig" ] && cfg="$stage/config.orig"
    if [ -n "$cfg" ]; then
        PREINITDEVICE=$(grep '^PREINITDEVICE=' "$cfg" 2>/dev/null | head -n 1 | cut -d= -f2-)
        if [ -n "$PREINITDEVICE" ] && [ ! -e "$PREINITDEVICE" ]; then
            log_msg "WARNING: PREINITDEVICE $PREINITDEVICE no longer exists; clearing"
            PREINITDEVICE=""
        fi
        [ -n "$PREINITDEVICE" ] && log_msg "PREINITDEVICE restored: $PREINITDEVICE"
    fi

    export BOOTMODE=false KEEPVERITY KEEPFORCEENCRYPT PATCHVBMETAFLAG \
           RECOVERYMODE LEGACYSAR PREINITDEVICE
    export PATH="$WORK_DIR:$PATH"
    log_msg "boot_patch flags KEEPVERITY=$KEEPVERITY KEEPFORCEENCRYPT=$KEEPFORCEENCRYPT PATCHVBMETAFLAG=$PATCHVBMETAFLAG RECOVERYMODE=$RECOVERYMODE LEGACYSAR=$LEGACYSAR"
    if ! sh ./boot_patch.sh stock_boot.img > boot_patch.log 2>&1; then
        cat boot_patch.log 2>/dev/null
        die "boot_patch.sh failed; boot untouched" 8
    fi
    [ -f new-boot.img ] || die "boot_patch.sh produced no new-boot.img; boot untouched" 8
    new_size=$(file_size new-boot.img)
    case "$new_size" in ''|*[!0-9]*) die "cannot size new-boot.img" 8 ;; esac
    if [ "$new_size" -le 0 ] || [ "$new_size" -gt "$part_size" ]; then
        die "new-boot.img size $new_size does not fit partition ($part_size); boot untouched" 8
    fi

    # Verify produced image by reopening it
    verify="$WORK_DIR/verify"; mkdir -p "$verify"
    cp -f new-boot.img "$verify/new-boot.img"
    ( cd "$verify" && ../magiskboot unpack new-boot.img >/dev/null 2>&1 \
        && ../magiskboot cpio ramdisk.cpio "extract init init.bin" >/dev/null 2>&1 ) \
        || die "new-boot.img reopen failed; boot untouched" 8
    if ( cd "$verify" && ../magiskboot decompress init.bin init.raw >/dev/null 2>&1 ) \
        && [ -s "$verify/init.raw" ]; then mv -f "$verify/init.raw" "$verify/init.bin"; fi
    if [ "$IS_TEGRA" = "1" ]; then
        grep -aq "want_initramfs" "$verify/init.bin" && ! grep -aq "skip_initramfs" "$verify/init.bin" \
            || die "new boot init is not want_initramfs; boot untouched" 8
    else
        grep -aqi "magisk" "$verify/init.bin" \
            || die "new boot init does not look like Magisk; boot untouched" 8
    fi
    new_sha=$(sha256sum new-boot.img | cut -d' ' -f1)

    dd if=new-boot.img of="$BOOT_BLOCK" bs=1048576 conv=fsync 2>/dev/null \
        || die "dd to boot partition failed; restore stock from /cache if needed" 9
    sync
    reread_sha=$(head -c "$new_size" "$BOOT_BLOCK" 2>/dev/null | sha256sum | cut -d' ' -f1)
    if [ "$reread_sha" != "$new_sha" ]; then
        log_msg "ERROR: boot re-read mismatch; restoring stock boot"
        dd if=stock_boot.img of="$BOOT_BLOCK" bs=1048576 conv=fsync 2>/dev/null; sync
        die "write verification failed; stock restore attempted" 9
    fi
    log_msg "OK: Magisk reinstalled and verified sha256=$new_sha size=$new_size"
    cd / 2>/dev/null
    rm -rf "$WORK_DIR"
    ;;
  *)
    echo "Usage: $0 {pre-backup|backup|post-backup|pre-restore|restore|post-restore}" >&2
    exit 2
    ;;
esac
exit 0
