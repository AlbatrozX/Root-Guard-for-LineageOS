# Français

# Root Guard for LineageOS — V5 (pré-release)


[![Licence MIT](https://img.shields.io/github/license/AlbatrozX/Root-Guard-for-LineageOS)](LICENSE)
🇫🇷 FR — Page vitrine : https://albatrozx.github.io/Root-Guard-for-LineageOS/

**Root LineageOS protégé pour NVIDIA Shield TV Pro 2019 et Freebox Pop Broadcom/Realtek — garde de boot et survie OTA Magisk/Lygisk.**

[🌐 EN — English](#english)

Préparé avec l'aide d'une IA et testé par moi-même.

![Root Guard for LineageOS](preview-fr.png)

**[⬇ Télécharger la pré-release](https://github.com/AlbatrozX/Root-Guard-for-LineageOS/releases)** · [Page vitrine](https://albatrozx.github.io/Root-Guard-for-LineageOS/) · [Sécurité](SECURITY.md) · [Changelog](CHANGELOG.md) · [Contribuer](CONTRIBUTING.md)

Projet indépendant, non affilié à LineageOS, Magisk ou Lygisk — merci à eux, crédits et liens officiels en bas de page.

> **Chez moi, ça a fonctionné et ça fonctionne toujours.** C'est une
> pré-release : testez avec précautions, gardez un boot de secours, et
> merci de me dire ce qui va / ne va pas si vous testez chez vous
> (issues bienvenues).
>
> Le projet est susceptible d'évoluer selon Magisk, Lygisk et
> LineageOS, qui bougent vite : avant une OTA ou un flash, un coup
> d'œil aux dernières releases et issues amont ci-dessous est une bonne
> habitude. Suivi hebdomadaire chaque dimanche. Tests de cette version :
> 29 tests en simulation.

## Quel fichier prendre ?

Un seul dépôt, parce que la paire de survie OTA Magisk officiel est commune à la Shield et aux deux Freebox : la séparer en deux dépôts la dupliquerait et les copies divergeraient. En revanche, chaque appareil a son entrée séparée ci-dessous et sa page dédiée.

| Ton cas | Fichiers à prendre | Page dédiée |
|---|---|---|
| Shield `foster`/`mdarcy` + **Lygisk** | [`99_shield_boot_guard.sh`](scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](scripts/shield/shield_boot_guard.rc) — **rien** de `scripts/common/` (Lygisk assure déjà la survie OTA) | [docs/shield-foster.md](docs/shield-foster.md) |
| Shield `foster`/`mdarcy` + **Magisk officiel** | [`99_shield_boot_guard.sh`](scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](scripts/shield/shield_boot_guard.rc) + [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) | [docs/shield-foster.md](docs/shield-foster.md) |
| Freebox Pop Broadcom `nicepool` + **Magisk officiel** | [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) — **rien** de `scripts/shield/` | [docs/freebox-nicepool.md](docs/freebox-nicepool.md) |
| Freebox Pop Realtek `nicepool_rtk` + **Magisk officiel** | [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) — **rien** de `scripts/shield/` | [docs/freebox-nicepool-rtk.md](docs/freebox-nicepool-rtk.md) |
| Freebox Pop (Broadcom ou Realtek) + **Lygisk** | **Rien par défaut** : Lygisk assure déjà la survie OTA ; n'ajouter un fichier de ce dépôt que pour un besoin particulier prouvé | [Broadcom](docs/freebox-nicepool.md) · [Realtek](docs/freebox-nicepool-rtk.md) |

## Ce que ça fait

Deux rôles séparés, 4 fichiers :

| Fichier | Rôle | Appareils |
|---|---|---|
| `scripts/shield/99_shield_boot_guard.sh` | Vérifie (`--check`, lecture seule) et répare en une passe (`--repair`) le littéral `skip_initramfs` → `want_initramfs` dans l'`init` du boot Shield | Shield `foster`/`mdarcy` uniquement |
| `scripts/shield/shield_boot_guard.rc` | Lanceur unique `exec_background` à `boot_completed` | Shield uniquement |
| `scripts/common/99-magisk.sh` | Survie OTA `addon.d` pour **Magisk officiel** (stage FBE-safe) | Shield + Freebox Pop |
| `scripts/common/stage_magisk_ota.sh` | Prépare atomiquement `/system/addon.d/magisk_stage/` + `device.conf` + manifeste SHA-256 | Shield + Freebox Pop |

## Compatibilité

| Appareil | LineageOS (23 déc. 2026) | Partition | Root |
|---|---|---|---|
| NVIDIA Shield TV Pro 2019 (`mdarcy`, builds `foster`) | 22.2 | `LNX` (alias `boot` vérifié équivalent) | Magisk officiel ou Lygisk pour le gardien ; survie OTA commune = Magisk officiel seulement |
| Freebox Pop Broadcom (`nicepool`) | 24.0 | `boot` | Magisk officiel seulement pour la survie OTA |
| Freebox Pop Realtek (`nicepool_rtk`, 32 bits chez Lucas) | 24.0 | `boot` | Magisk officiel seulement pour la survie OTA |

**Règle anti-doublon :** sous Lygisk, ne jamais installer
`scripts/common/99-magisk.sh` ni lancer le stage : Lygisk fournit déjà
sa survie OTA. Le stage détecte Lygisk (contenu/payload, pas seulement
le nom de package) et refuse.

## Ce que la V5 corrige par rapport à la V4/V4.1

- Aucune restauration automatique sur simple différence de SHA.
- Aucun démon toutes les 2 secondes, aucun `inotifyd`, aucun polling.
- Un seul lanceur (`.rc` en `exec_background`, script hors `service.d`).
- Aucun hook `post-fs-data`/`powerctl` bloquant, aucun anti-Rescue-Party,
  aucun réglage VM.
- `--check` réellement en lecture seule ; `--repair` explicite, root requis,
  erreurs avec codes de sortie non nuls.
- Identification stricte de l'appareil ; refus si inconnu, A/B, `init_boot`,
  ou si `boot` et `LNX` ne résolvent pas vers le même bloc.
- Vérifications avant écriture : sauvegarde complète vérifiée, hexpatch de
  l'`init` actuel seulement (jamais un binaire en cache), réouverture de
  l'image produite, taille ≤ partition, relecture après écriture comparée
  en SHA-256. Restauration uniquement du backup de la même session si la
  relecture échoue.
- Aucun hexpatch global de `/system/addon.d/`.
- `PREINITDEVICE` préservé en `pre-backup` (champ seul, existence vérifiée),
  jamais l'ancien SHA ni les anciens flags.
- `# ADDOND_VERSION=2` comme le script officiel Magisk.
- Flags capturés via `get_flags` officiel au stage, écrits dans
  `device.conf` ; OTA refusée si `FLAGS_VALIDATED != 1`.
- Stage atomique (temporaire → vérification manifeste → bascule →
  re-vérification → rollback), refus Lygisk, stage incomplet refusé.
- Verrou récupérable (PID + âge), log avec rotation simple.

## Installation (à valider sur matériel, pas encore prouvée)

Shield, gardien seul (Magisk officiel ou Lygisk) :

```sh
adb push scripts/shield/99_shield_boot_guard.sh /data/local/tmp/
adb shell "su -c 'mkdir -p /data/adb/boot_guard && cp /data/local/tmp/99_shield_boot_guard.sh /data/adb/boot_guard/ && chmod 755 /data/adb/boot_guard/99_shield_boot_guard.sh && /data/adb/boot_guard/99_shield_boot_guard.sh --check'"
```

N'installer le `.rc` qu'après avoir prouvé manuellement `--check` puis
`--repair`, et vérifié que SELinux laisse init exécuter le script depuis
`/data/adb` (à confirmer selon les retours). Sinon, lancer `--repair` manuellement
après chaque mise à jour Magisk/Lygisk.

Survie OTA Magisk officiel (Shield ou Freebox, jamais sous Lygisk) :

```sh
# 1) installer scripts/common/99-magisk.sh dans /system/addon.d/ (755)
# 2) préparer le stage, puis RELIRE device.conf avant toute OTA
adb shell "su -c 'sh /data/local/tmp/stage_magisk_ota.sh'"
adb shell "su -c 'cat /system/addon.d/magisk_stage/device.conf'"
```

Relancer le stage après chaque mise à jour de Magisk.

## Tests

```sh
sh tests/run_tests.sh
```

Simulation uniquement : syntaxe, LF, garde-fous, `--check` lecture seule,
`--repair` avec faux `magiskboot`, verrou périmé/vivant, refus Lygisk,
stage atomique + manifeste, refus flags non validés. ShellCheck non
disponible dans l'environnement de préparation : à ajouter en CI.

## Reste à tester sur matériel

Voir `SECURITY.md` (procédure de test et rollback par appareil) · [Contribuer](CONTRIBUTING.md).

## Crédits et projets amont

Projet indépendant, non affilié à LineageOS, Magisk ou Lygisk. Il n'existe que grâce aux projets suivants — les suivre et les
créditer, c'est aussi savoir quand ce dépôt doit changer :

- **Magisk** (officiel) : https://github.com/topjohnwu/Magisk
  - Issue #8297 (`skip_initramfs` sur Tegra/`cboot`, Shield) :
    https://github.com/topjohnwu/Magisk/issues/8297
  - Issue #10292 (panic mode chargeur, appareils `skip_initramfs`) :
    https://github.com/topjohnwu/Magisk/issues/10292
- **Lygisk** : https://github.com/programminghoch10/Lygisk
- **LineageOS** : https://lineageos.org
  - NVIDIA Shield TV Pro 2019 — nom de code `mdarcy`, builds `foster` :
    https://wiki.lineageos.org/devices/foster/
  - Freebox Pop Broadcom — nom de code `nicepool` :
    https://wiki.lineageos.org/devices/nicepool/
  - Freebox Pop Realtek — nom de code `nicepool_rtk` :
    https://wiki.lineageos.org/devices/nicepool_rtk/

Noms de code exacts utilisés dans ce dépôt : `foster`, `mdarcy`,
`nicepool`, `nicepool_rtk`. Ne jamais mélanger les deux variantes
Freebox Pop.

## Licence

© 2026 Lucas Soboul (AlbatrozX) — licence [MIT](LICENSE). Vous pouvez utiliser, partager et modifier ce projet, à condition de garder le copyright et la licence : l'attribution à Lucas Soboul (AlbatrozX) est obligatoire, personne ne peut s'approprier la création du projet.

---

# English

# Root Guard for LineageOS — V5 (pre-release)


[![MIT License](https://img.shields.io/github/license/AlbatrozX/Root-Guard-for-LineageOS)](LICENSE)
🌐 EN — Project page: https://albatrozx.github.io/Root-Guard-for-LineageOS/

**Protected LineageOS root for NVIDIA Shield TV Pro 2019 and Freebox Pop Broadcom/Realtek — boot guard and Magisk/Lygisk OTA survival.**

[🇫🇷 FR — Français](#français)

Prepared with the help of an AI and tested by myself.

![Root Guard for LineageOS](preview-en.png)

**[⬇ Download the pre-release](https://github.com/AlbatrozX/Root-Guard-for-LineageOS/releases)** · [Showcase page](https://albatrozx.github.io/Root-Guard-for-LineageOS/?lang=en) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

Independent project, not affiliated with LineageOS, Magisk or Lygisk — thanks to them, credits and official links at the bottom of this page.

> **At home, it worked and it still works.** This is a pre-release:
> test with care, keep a rescue boot image, and thanks for telling me
> what works / doesn't work if you test it at home (issues welcome).
>
> The project may evolve with Magisk, Lygisk and LineageOS, which move
> fast: before an OTA or a flash, checking the latest upstream releases
> and issues below is a good habit. Reviewed weekly, every Sunday.
> This version: 29 simulation tests.

## Which file should I use?

One single repository, because the official-Magisk OTA survival pair is shared by the Shield and both Freebox variants: splitting it into two repositories would duplicate it and the copies would diverge. Each device still has its own separate entry below and its own dedicated page.

| Your case | Files to use | Dedicated page |
|---|---|---|
| Shield `foster`/`mdarcy` + **Lygisk** | [`99_shield_boot_guard.sh`](scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](scripts/shield/shield_boot_guard.rc) — **nothing** from `scripts/common/` (Lygisk already provides OTA survival) | [docs/shield-foster.md](docs/shield-foster.md) |
| Shield `foster`/`mdarcy` + **official Magisk** | [`99_shield_boot_guard.sh`](scripts/shield/99_shield_boot_guard.sh) + [`shield_boot_guard.rc`](scripts/shield/shield_boot_guard.rc) + [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) | [docs/shield-foster.md](docs/shield-foster.md) |
| Freebox Pop Broadcom `nicepool` + **official Magisk** | [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) — **nothing** from `scripts/shield/` | [docs/freebox-nicepool.md](docs/freebox-nicepool.md) |
| Freebox Pop Realtek `nicepool_rtk` + **official Magisk** | [`99-magisk.sh`](scripts/common/99-magisk.sh) + [`stage_magisk_ota.sh`](scripts/common/stage_magisk_ota.sh) — **nothing** from `scripts/shield/` | [docs/freebox-nicepool-rtk.md](docs/freebox-nicepool-rtk.md) |
| Freebox Pop (Broadcom or Realtek) + **Lygisk** | **Nothing by default**: Lygisk already provides OTA survival; only add a file from this repository for a proven specific need | [Broadcom](docs/freebox-nicepool.md) · [Realtek](docs/freebox-nicepool-rtk.md) |

## What it does

Two separate roles, 4 files:

| File | Role | Devices |
|---|---|---|
| `scripts/shield/99_shield_boot_guard.sh` | `--check` (read-only) and one-shot `--repair` of the `skip_initramfs` → `want_initramfs` literal in the Shield boot `init` | Shield `foster`/`mdarcy` only |
| `scripts/shield/shield_boot_guard.rc` | Single `exec_background` launcher at `boot_completed` | Shield only |
| `scripts/common/99-magisk.sh` | `addon.d` OTA survival for **official Magisk** (FBE-safe staging) | Shield + Freebox Pop |
| `scripts/common/stage_magisk_ota.sh` | Atomically prepares `/system/addon.d/magisk_stage/` + `device.conf` + SHA-256 manifest | Shield + Freebox Pop |

**Anti-duplicate rule:** under Lygisk, never install
`scripts/common/99-magisk.sh` or run the stage — Lygisk already provides
OTA survival. The stage detects Lygisk by content/payload and refuses.

## V5 fixes over V4/V4.1

No restore on mere SHA difference; no 2-second daemon or polling; single
non-blocking launcher; no `post-fs-data`/`powerctl` hooks; truly
read-only `--check`; strict device identification with fail-closed
refusals (unknown device, A/B, `init_boot`, `boot`≠`LNX`); verified
backup, hexpatch of the current `init` only, reopen-and-verify produced
image, size ≤ partition, post-write re-read SHA-256 comparison;
`PREINITDEVICE` preserved alone in `pre-backup`; `# ADDOND_VERSION=2`;
flags captured via official `get_flags` into `device.conf` with OTA
refused until validated; atomic staging with manifest and rollback;
recoverable lock; explicit error codes.

## Tests

```sh
sh tests/run_tests.sh
```

Simulation only. ShellCheck was unavailable in the preparation
environment; add it in CI. See `SECURITY.md` for the hardware test and
rollback procedure still required per device.

## Credits and upstream projects

Independent project, not affiliated with LineageOS, Magisk or Lygisk. It only exists thanks to the following projects — following and crediting them is also how we know when this repository must change:
and crediting them is also how we know when this repository must change:

- **Magisk** (official): https://github.com/topjohnwu/Magisk
  - Issue #8297 (`skip_initramfs` on Tegra/`cboot`, Shield):
    https://github.com/topjohnwu/Magisk/issues/8297
  - Issue #10292 (charger-mode panic, `skip_initramfs` devices):
    https://github.com/topjohnwu/Magisk/issues/10292
- **Lygisk**: https://github.com/programminghoch10/Lygisk
- **LineageOS**: https://lineageos.org
  - NVIDIA Shield TV Pro 2019 — codename `mdarcy`, `foster` builds:
    https://wiki.lineageos.org/devices/foster/
  - Freebox Pop Broadcom — codename `nicepool`:
    https://wiki.lineageos.org/devices/nicepool/
  - Freebox Pop Realtek — codename `nicepool_rtk`:
    https://wiki.lineageos.org/devices/nicepool_rtk/

Exact codenames used in this repository: `foster`, `mdarcy`,
`nicepool`, `nicepool_rtk`. Never mix up the two Freebox Pop variants.

## License

© 2026 Lucas Soboul (AlbatrozX) — [MIT](LICENSE) license. You may use, share and modify this project, provided you keep the copyright and license notices: attribution to Lucas Soboul (AlbatrozX) is required, and nobody may claim they created this project.
