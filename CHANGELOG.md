# Français

## V5 (23 déc. 2026, expérimental, simulation seulement)

Réécriture prudente après audit V4/V4.1 non publiable : voir README
« Ce que la V5 corrige ». Aucun dépôt créé, rien installé, rien publié.

## État des sources au 23 déc. 2026

### Officiel

- Magisk **v31.1** (changelog 24 oct. 2026) :
  https://topjohnwu.github.io/Magisk/changes.html
- `addon.d.sh` officiel : `# ADDOND_VERSION=2`, trampoline vers
  `/data/adb/magisk`, `pre-backup` extrait `.backup/.magisk`
  (`config.orig`), `main()` relit `PREINITDEVICE`, appelle `get_flags`,
  `find_boot_image`, `install_magisk` :
  https://github.com/topjohnwu/Magisk/blob/master/scripts/addon.d.sh
- `boot_patch.sh` n'appelle pas `get_flags` ; flags par défaut `false`
  si absents (`KEEPVERITY`, `KEEPFORCEENCRYPT`, `PATCHVBMETAFLAG`,
  `RECOVERYMODE`, `LEGACYSAR`) :
  https://raw.githubusercontent.com/topjohnwu/Magisk/master/scripts/boot_patch.sh
- LineageOS `foster` 22.2 (build relevé 22.2-20261221), `mdarcy` couvert
  par les builds `foster` :
  https://wiki.lineageos.org/devices/foster/install/variant1/
  https://download.lineageos.org/devices/foster
- LineageOS `nicepool`/`nicepool_rtk` 24.0 (build `nicepool` relevé
  24.0-20261217), noyau 5.15 :
  https://download.lineageos.org/devices/nicepool
- backuptool LineageOS (référence 19.1 ; branches 22.2/24.0 à revérifier
  dans le ZIP OTA) : ordre pre-backup/backup/post-backup puis
  pre-restore/restore/post-restore, version de script lue dans l'en-tête :
  https://github.com/LineageOS/android_vendor_lineage/blob/lineage-19.1/prebuilt/common/bin/backuptool.sh
- PR Magisk #9934 fusionnée le 25 août 2026 : crash `magiskboot dtb
  patch` sur `skip_initramfs` depuis v26.4 corrigé :
  https://github.com/topjohnwu/Magisk/pull/9934

### Fork communautaire

- Lygisk **v31.1** (release actuelle ; date 8 nov. 2026 selon un
  agrégateur) : survie OTA A-only/FBE via payload `addon.d` autonome ;
  patch manuel de `boot.img` = utiliser Magisk :
  https://github.com/programminghoch10/Lygisk/

### Communauté / forums (non officiel)

- Issue Magisk #8297 : retour détaillé sur `darcy` LOS 22.2 / Magisk
  30.7, `skip_initramfs` injecté par cboot, `force_normal_boot` inutile,
  hexpatch du littéral dans `magiskinit` testé par l'utilisateur.
  Pas une validation officielle, pas automatiquement prouvé sur `mdarcy` :
  https://github.com/topjohnwu/Magisk/issues/8297
- Issue Magisk #10292 ouverte le 29 nov. 2026 : panic PID 1 en mode
  charger sur appareils `skip_initramfs` depuis v31.0 ; non corrigée
  dans v31.1 (antérieure). Impact Android TV probablement faible :
  https://github.com/topjohnwu/Magisk/issues
- XDA Amlogic : migration `nicepool`/`nicepool_rtk` 22.2/4.9 →
  24.0/5.15 :
  https://xdaforums.com/t/official-lineageos-22-for-amlogic-gxl-g12a-sm1-family-devices-android-tv-tablet.4649881/
- XDA, module fallback addon.d/cache (11 déc. 2026, testé sur un autre
  appareil) : confirme le trampoline Magisk et la préservation
  `PREINITDEVICE`, à titre d'exemple communautaire seulement :
  https://xdaforums.com/t/module-a-only-magisk-addon-d-cache-fallback-keep-magisk-across-lineageos-otas-on-encrypted-data.4812386/

### Non prouvé / à revérifier chaque semaine

- Correctif upstream Shield `skip_initramfs` : non prouvé.
- État FBE exact par variante/configuration : détecter, ne pas supposer.
- Nom de partition Shield `LNX` vs `boot` sur l'appareil réel.
- Contenu backuptool des branches LineageOS 22.2 et 24.0.
- Espace libre `/system` pour le stage/payload.

## Suivi hebdomadaire suggéré

Chaque semaine : releases Magisk/Lygisk, issues 8297/10292, builds
LineageOS foster/nicepool, fils XDA Shield/Amlogic, puis re-tester en
simulation avant tout changement de script.

---

# English

## Changelog

Version 5.0.0-experimental.1 is an intentional pre-release with 29 simulation tests. It keeps the Shield and Freebox Pop variants separate, protects the boot image and supports Magisk or Lygisk OTA survival paths. Hardware validation remains required before any stable release.

Prepared with the help of an AI and tested by myself.
