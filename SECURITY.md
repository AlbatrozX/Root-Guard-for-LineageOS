# Français

## Pré-release, évolution rapide

Ce projet dépend de Magisk, Lygisk et LineageOS (`foster`/`mdarcy`,
`nicepool`, `nicepool_rtk`). Il peut changer du jour au lendemain selon
les découvertes, correctifs ou nouveaux bugs des projets amont. Avant
toute OTA ou tout flash : vérifier les dernières releases et issues
amont (notamment Magisk #8297 et #10292), et l'état de ce dépôt.
Suivi : contrôle hebdomadaire chaque dimanche. Une version qui
fonctionnait la semaine précédente n'est pas garantie sûre la suivante.

## Modèle de risque

Ces scripts écrivent dans la partition de boot (`LNX` Shield, `boot`
Freebox) et exécutent des binaires Magisk stagés dans `/system/addon.d`
en recovery, avec privilèges élevés. Une image incorrecte peut empêcher
le démarrage. Les binaires stagés sont une surface de confiance : s'ils
sont modifiés, ils seront exécutés en recovery. Le manifeste SHA-256
détecte une corruption accidentelle, pas un attaquant root.

Garde-fous V5 : fail-closed (appareil inconnu, A/B, `init_boot`, flags
non validés, stage incomplet/corrompu, image non vérifiable = aucune
écriture), sauvegarde vérifiée avant écriture, relecture après écriture,
aucune restauration automatique d'ancien boot après OTA.

## Non prouvé (à tester sur matériel, un appareil à la fois)

1. SELinux : init peut-il exécuter `/data/adb/boot_guard/*.sh` via le
   `.rc` ? Sinon, lancement manuel ou autre emplacement à valider.
2. Shield `mdarcy` réel : nom/résolution `boot` vs `LNX`, taille LNX,
   `magiskboot unpack` de la partition, boot après `--repair`.
3. OTA réelle LineageOS par appareil : ordre backuptool 22.2/24.0,
   `post-restore` synchrone, montage `/system`, `/cache` inscriptible,
   `PREINITDEVICE` restauré, root présent après reboot.
4. Flags `get_flags` capturés sous Android vs en recovery : comparer.
5. Freebox 32 bits : binaires Magisk 32/64, `magisk32`, espace libre
   `/system` pour le stage.
6. Lygisk : détection sur installation réelle, aucun écrasement.
7. Coupure pendant écriture, verrou périmé, log persistant.

## Procédure de test prudente

1. Sauvegarder le boot stock exact de la build installée (hash noté),
   vérifier l'accès fastboot et la commande de restauration.
2. `--check` d'abord, lire la sortie, ne pas passer à `--repair` si
   l'état est `unknown`.
3. `--repair` une fois, reboot, vérifier root + `magisk -v`, relancer
   `--check` (doit dire `want`).
4. Stage, relire `device.conf`, seulement ensuite OTA de test.
5. Après OTA : vérifier root, log `ota.log`, `PREINITDEVICE`.

## Rollback

- Shield : reflasher le boot stock sauvegardé sur la partition boot/LNX
  via fastboot (nom exact vérifié sur l'appareil), ou restaurer le
  backup horodaté de `/data/adb/boot_guard/` si le système démarre.
- Freebox : reflasher le `boot.img` stock de la build exacte via
  fastboot ; copie éventuelle dans `/cache/magisk_stock_boot.img`.
- Retirer le `.rc`, le script gardien et le stage pour revenir à l'état
  d'origine ; sous Lygisk, ne pas toucher à son payload `addon.d`.

## Signalement

Aucun canal public pour l'instant (projet non publié). Ne jamais joindre
`keybox.xml`, numéro de série, IP locale, token ou chemin personnel à un
rapport.

---

# English

## Security

This is an intentional pre-release. Test on one device at a time, keep a verified rescue boot image, run `--check` before any `--repair`, and check the latest Magisk, Lygisk and LineageOS releases before an OTA or a flash. The scripts fail closed on unknown devices or incomplete staging, but hardware behaviour is not yet fully proven.

Prepared with the help of an AI and tested by myself.
