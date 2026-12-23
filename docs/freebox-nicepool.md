# Freebox Player Pop Broadcom — `nicepool`

> Expérimental, non prouvé sur matériel. Voir [SECURITY.md](../SECURITY.md) avant tout essai. Ne pas confondre avec la variante Realtek [`nicepool_rtk`](freebox-nicepool-rtk.md).

## Quel fichier prendre ?

- **Freebox Broadcom + Magisk officiel :** [`99-magisk.sh`](../scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](../scripts/common/stage_magisk_ota.sh). Rien de `scripts/shield/` : la Freebox n'a ni `cboot`, ni partition `LNX`, ni problème `skip_initramfs`.
- **Freebox Broadcom + Lygisk :** rien par défaut, Lygisk assure déjà la survie OTA.

## Rôle

Survie OTA `addon.d` pour Magisk officiel : le stage prépare atomiquement `/system/addon.d/magisk_stage/` (binaires, `device.conf`, manifeste SHA-256) pendant qu'Android tourne, puis `99-magisk.sh` repatche le nouveau `boot` pendant l'OTA LineageOS. OTA refusée si les flags de `device.conf` n'ont pas été relus et validés.

## Ordre prudent

1. Installer `99-magisk.sh` dans `/system/addon.d/` (755).
2. Lancer le stage, relire `device.conf`, valider les flags.
3. Relancer le stage après chaque mise à jour de Magisk.

Retour : [README](../README.md) · [English version](../README.en.md)

---

# Freebox Player Pop Broadcom — `nicepool` (English)

> Experimental, not hardware-proven. See [SECURITY.md](../SECURITY.md) before any attempt. Do not confuse with the Realtek [`nicepool_rtk`](freebox-nicepool-rtk.md) variant.

## Which file should I use?

- **Freebox Broadcom + official Magisk:** [`99-magisk.sh`](../scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](../scripts/common/stage_magisk_ota.sh). Nothing from `scripts/shield/`: the Freebox has no `cboot`, no `LNX` partition and no `skip_initramfs` problem.
- **Freebox Broadcom + Lygisk:** nothing by default; Lygisk already provides OTA survival.

## Role

`addon.d` OTA survival for official Magisk: the stage atomically prepares `/system/addon.d/magisk_stage/` (binaries, `device.conf`, SHA-256 manifest) while Android is running, then `99-magisk.sh` re-patches the new `boot` during the LineageOS OTA. The OTA is refused if the `device.conf` flags have not been re-read and validated.

## Safe order

1. Install `99-magisk.sh` into `/system/addon.d/` (755).
2. Run the stage, re-read `device.conf`, validate the flags.
3. Re-run the stage after each Magisk update.

Back: [README](../README.md) · [English version](../README.en.md)
