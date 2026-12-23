#!/bin/sh
# Simulation tests for V5 scripts. No device, no root, no partition writes
# outside a temp dir. Fake magiskboot + regular files as partitions.
set -u
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
GUARD="$ROOT/scripts/shield/99_shield_boot_guard.sh"
STAGE="$ROOT/scripts/common/stage_magisk_ota.sh"
ADDON="$ROOT/scripts/common/99-magisk.sh"
TMP=$(mktemp -d)
# Keep script temp dirs inside the sandbox (CI has no /data/local/tmp)
TMPDIR="$TMP"; export TMPDIR
trap 'rm -rf "$TMP"' EXIT INT TERM
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); echo "ok - $1"; }
bad()  { FAIL=$((FAIL+1)); echo "FAIL - $1"; }
assert_eq() { [ "$1" = "$2" ] && ok "$3" || bad "$3 (got '$1' want '$2')"; }

# --- syntax ---
for f in "$GUARD" "$STAGE" "$ADDON"; do
    sh -n "$f" && ok "sh -n $(basename "$f")" || bad "sh -n $(basename "$f")"
    grep -q "$(printf '\r')" "$f" && bad "CRLF in $f" || ok "LF only $(basename "$f")"
done
grep -q '^# ADDOND_VERSION=2' "$ADDON" && ok "ADDOND_VERSION=2 present" || bad "ADDOND_VERSION missing"
# forbidden V4 patterns
grep -q 'sleep 2' "$GUARD" && bad "daemon polling still present" || ok "no 2s daemon"
grep -q 'early-recover\|--shutdown\|disable_rescue' "$GUARD" && bad "dangerous modes remain" || ok "no early/shutdown/rescue hacks"
grep -q 'addon.d/\*' "$GUARD" && bad "global addon.d patch remains" || ok "no global addon.d hexpatch"

# --- fake magiskboot ---
# unpack <img>: creates ramdisk.cpio (copy of img) ; cpio ramdisk "extract init init.bin":
# init.bin = ramdisk content; "add 0750 init init.bin": ramdisk = init.bin
# hexpatch <file> <skiphex> <wanthex>: sed skip->want ; repack <orig> <out>: cp ramdisk.cpio out
# decompress: fail (init not compressed)
mkdir -p "$TMP/magisk"
cat > "$TMP/magisk/magiskboot" <<'EOF'
#!/bin/sh
case "$1" in
  unpack) cp -f "$2" ramdisk.cpio ;;
  cpio)
    case "$3" in
      "extract init init.bin") cp -f ramdisk.cpio init.bin ;;
      "extract .backup/.magisk config.orig") printf 'PREINITDEVICE=/dev/block/by-name/cache\n' > config.orig ;;
      "add 0750 init init.bin") cp -f init.bin ramdisk.cpio ;;
      *) exit 1 ;;
    esac ;;
  hexpatch) sed -i 's/skip_initramfs/want_initramfs/g' "$2" ;;
  repack) cp -f ramdisk.cpio "$3" ;;
  decompress) exit 1 ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$TMP/magisk/magiskboot"
printf 'magiskinit skip_initramfs payload\n' > "$TMP/magisk/magiskinit"
for f in magisk init-ld magiskpolicy busybox boot_patch.sh util_functions.sh addon.d.sh magisk32; do
    echo "fake $f" > "$TMP/magisk/$f"
done
# util_functions with get_flags for stage test
cat > "$TMP/magisk/util_functions.sh" <<'EOF'
get_flags() {
  KEEPVERITY=true; KEEPFORCEENCRYPT=true; PATCHVBMETAFLAG=false
  RECOVERYMODE=false; LEGACYSAR=false
}
EOF

# --- guard: unknown device refused ---
printf 'boot skip_initramfs\n' > "$TMP/LNX"
BG_DEVICE=unknowndev BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" sh "$GUARD" --check >/dev/null 2>&1
assert_eq "$?" "3" "guard refuses unknown device"

# --- guard: --check is read-only ---
before=$(sha256sum "$TMP/LNX" "$TMP/magisk/magiskinit")
BG_DEVICE=mdarcy BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") sh "$GUARD" --check >/dev/null 2>&1
rc=$?
after=$(sha256sum "$TMP/LNX" "$TMP/magisk/magiskinit")
assert_eq "$rc" "10" "guard --check reports skip_initramfs (rc=10)"
assert_eq "$before" "$after" "guard --check writes nothing"

# --- guard: --repair patches and verifies ---
BG_DEVICE=mdarcy BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") BG_SKIP_ROOT_CHECK=1 \
  sh "$GUARD" --repair >/dev/null 2>&1
assert_eq "$?" "0" "guard --repair succeeds in simulation"
grep -q want_initramfs "$TMP/LNX" && ! grep -q skip_initramfs "$TMP/LNX" \
  && ok "LNX init patched to want_initramfs" || bad "LNX not patched"
grep -q want_initramfs "$TMP/magisk/magiskinit" \
  && ok "magiskinit patched" || bad "magiskinit not patched"
ls "$TMP"/safe/lnx_backup_*.img >/dev/null 2>&1 \
  && ok "LNX backup created" || bad "no LNX backup"
# second repair: already want, no rewrite error
BG_DEVICE=mdarcy BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") BG_SKIP_ROOT_CHECK=1 \
  sh "$GUARD" --repair >/dev/null 2>&1
assert_eq "$?" "0" "guard --repair idempotent when already want"

# --- guard: stale lock recovered, live lock respected ---
mkdir -p "$TMP/safe/.lock"; echo "999999 1" > "$TMP/safe/.lock/owner"
BG_DEVICE=mdarcy BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") BG_SKIP_ROOT_CHECK=1 \
  sh "$GUARD" --repair >/dev/null 2>&1
assert_eq "$?" "0" "stale lock recovered"
mkdir -p "$TMP/safe/.lock"; echo "$$ $(date +%s)" > "$TMP/safe/.lock/owner"
BG_DEVICE=mdarcy BG_BOOT_BLOCK="$TMP/LNX" BG_MAGISK_DIR="$TMP/magisk" \
  BG_SAFE_DIR="$TMP/safe" BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") BG_SKIP_ROOT_CHECK=1 \
  sh "$GUARD" --repair >/dev/null 2>&1
assert_eq "$?" "5" "live lock respected"
rm -rf "$TMP/safe/.lock"

# --- stage: Lygisk refused ---
mkdir -p "$TMP/system/addon.d"
BG_DEVICE=nicepool_rtk BG_MAGISK_DIR="$TMP/magisk" BG_SYSTEM_DIR="$TMP/system" \
  BG_SKIP_ROOT_CHECK=1 BG_SKIP_REMOUNT=1 BG_LYGISK_DETECTED=1 \
  sh "$STAGE" >/dev/null 2>&1
assert_eq "$?" "10" "stage refuses Lygisk"

# --- stage: unknown device refused ---
BG_DEVICE=whatever BG_MAGISK_DIR="$TMP/magisk" BG_SYSTEM_DIR="$TMP/system" \
  BG_SKIP_ROOT_CHECK=1 BG_SKIP_REMOUNT=1 sh "$STAGE" >/dev/null 2>&1
assert_eq "$?" "3" "stage refuses unknown device"

# --- stage: atomic stage + manifest + conf (Freebox) ---
BG_DEVICE=nicepool_rtk BG_MAGISK_DIR="$TMP/magisk" BG_SYSTEM_DIR="$TMP/system" \
  BG_SKIP_ROOT_CHECK=1 BG_SKIP_REMOUNT=1 sh "$STAGE" >"$TMP/stage.log" 2>&1
assert_eq "$?" "0" "stage succeeds in simulation"
[ -f "$TMP/system/addon.d/magisk_stage/manifest.sha256" ] \
  && ok "stage manifest present" || bad "stage manifest missing"
( cd "$TMP/system/addon.d/magisk_stage" && sha256sum -c manifest.sha256 >/dev/null 2>&1 ) \
  && ok "stage manifest verifies" || bad "stage manifest broken"
grep -q '^FLAGS_VALIDATED=1' "$TMP/system/addon.d/magisk_stage/device.conf" \
  && ok "flags captured via get_flags" || bad "flags not validated"
ls "$TMP/system/addon.d"/.magisk_stage.tmp.* >/dev/null 2>&1 \
  && bad "temp stage left behind" || ok "no temp stage left"

# --- addon: unvalidated flags refused, boot untouched ---
printf 'stock boot magisk\n' > "$TMP/boot"
sed -i 's/^FLAGS_VALIDATED=.*/FLAGS_VALIDATED=0/' \
  "$TMP/system/addon.d/magisk_stage/device.conf"
# manifest now stale on purpose too; flags check happens in load_conf first
BG_DEVICE=nicepool_rtk BG_BOOT_BLOCK="$TMP/boot" BG_S="$TMP/system" \
  BG_C="$TMP/backupdir" BG_TMP="$TMP" BG_SKIP_BACKUPTOOL=1 \
  BG_PARTITION_SIZE=$(wc -c < "$TMP/LNX") sh "$ADDON" post-restore >/dev/null 2>&1
rc=$?
[ "$rc" != "0" ] && ok "addon refuses unvalidated/corrupt stage" || bad "addon accepted bad stage"
grep -q 'stock boot' "$TMP/boot" && ok "boot untouched on refusal" || bad "boot modified on refusal"

echo "---"
echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" = "0" ]
