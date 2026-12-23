# Root Guard for LineageOS — V5 (pre-release)


[![MIT License](https://img.shields.io/github/license/AlbatrozX/Root-Guard-for-LineageOS)](LICENSE)
🌐 EN — Project page: https://albatrozx.github.io/Root-Guard-for-LineageOS/

**Protected LineageOS root for NVIDIA Shield TV Pro 2019 and Freebox Pop Broadcom/Realtek — boot guard and Magisk/Lygisk OTA survival.**

[Version française](README.md)

Prepared with AI assistance and tested by me.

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
