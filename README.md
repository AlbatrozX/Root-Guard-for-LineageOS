# LineageOS Root Guard — V5 (expérimental)

**Root LineageOS protégé pour NVIDIA Shield TV Pro 2019 et Freebox Pop Broadcom/Realtek — garde de boot et survie OTA Magisk/Lygisk.**

[English version](README.en.md)

Préparé avec l'aide d'une IA et testé par moi-même.

> **État : expérimental, non prouvé sur matériel.** Testé uniquement en
> simulation (29 tests, faux `magiskboot`, fichiers à la place des
> partitions). Ne pas publier comme fiable, ne pas installer sans boot
> stock de secours et procédure fastboot maîtrisée.


> **⚠️ Projet expérimental, susceptible de changer du jour au lendemain.**
> Ce projet dépend de projets amont (Magisk, Lygisk, LineageOS) qui
> évoluent vite : une découverte, un correctif ou un nouveau bug chez eux
> peut rendre une version de ce dépôt obsolète ou dangereuse du jour au
> lendemain. **Avant toute OTA ou tout flash, vérifier les dernières
> releases et issues des projets amont ci-dessous.** Suivi de ce dépôt :
> contrôle hebdomadaire chaque dimanche (après les compilations et
> retours du samedi), avant de décider quoi que ce soit le lundi.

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
`/data/adb` (point non prouvé). Sinon, lancer `--repair` manuellement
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

Voir `SECURITY.md` (procédure de test et rollback par appareil).

## Crédits et projets amont

Ce projet n'existe que grâce aux projets suivants — les suivre et les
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

Licence : à décider après audit de provenance (ne pas supposer MIT si du code amont est repris).
