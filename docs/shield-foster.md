# NVIDIA Shield TV Pro 2019 — `foster` / `mdarcy`

> Expérimental, non prouvé sur matériel. Voir [SECURITY.md](../SECURITY.md) avant tout essai.

## Quel fichier prendre ?

- **Shield + Lygisk :** [`99_shield_boot_guard.sh`](../scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](../scripts/shield/shield_boot_guard.rc). Rien de `scripts/common/` : Lygisk assure déjà la survie OTA, un doublon la casserait.
- **Shield + Magisk officiel :** les deux fichiers ci-dessus, plus [`99-magisk.sh`](../scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](../scripts/common/stage_magisk_ota.sh) pour la survie OTA.

## Pourquoi un gardien Shield ?

Le bootloader Tegra `cboot` fournit `skip_initramfs` à `magiskinit`, qui prend alors le mauvais chemin de démarrage. Le gardien vérifie (`--check`, lecture seule) et répare en une passe explicite (`--repair`) le littéral en `want_initramfs` dans l'`init` actuel du boot (`LNX`). Il ne restaure jamais un ancien boot sur simple différence de SHA et ne tourne pas en démon.

## Ordre prudent

1. `--check` manuel d'abord, puis `--repair` manuel après chaque mise à jour Magisk/Lygisk.
2. N'installer le `.rc` qu'après avoir prouvé que SELinux laisse init exécuter le script depuis `/data/adb` (non prouvé).
3. Magisk officiel seulement : installer `99-magisk.sh`, lancer le stage, relire `device.conf` avant toute OTA, relancer le stage après chaque mise à jour Magisk.

Retour : [README](../README.md) · [English version](../README.en.md)

---

# NVIDIA Shield TV Pro 2019 — `foster` / `mdarcy` (English)

> Experimental, not hardware-proven. See [SECURITY.md](../SECURITY.md) before any attempt.

## Which file should I use?

- **Shield + Lygisk:** [`99_shield_boot_guard.sh`](../scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](../scripts/shield/shield_boot_guard.rc). Nothing from `scripts/common/`: Lygisk already provides OTA survival, and a duplicate would break it.
- **Shield + official Magisk:** the two files above, plus [`99-magisk.sh`](../scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](../scripts/common/stage_magisk_ota.sh) for OTA survival.

## Why a Shield guard?

The Tegra `cboot` bootloader passes `skip_initramfs` to `magiskinit`, which then takes the wrong boot path. The guard checks (`--check`, read-only) and repairs in one explicit pass (`--repair`) the literal to `want_initramfs` in the current boot `init` (`LNX`). It never restores an old boot on a mere SHA difference and does not run as a daemon.

## Safe order

1. Manual `--check` first, then manual `--repair` after each Magisk/Lygisk update.
2. Only install the `.rc` after proving SELinux lets init execute the script from `/data/adb` (unproven).
3. Official Magisk only: install `99-magisk.sh`, run the stage, re-read `device.conf` before any OTA, re-run the stage after each Magisk update.

Back: [README](../README.md) · [English version](../README.en.md)
