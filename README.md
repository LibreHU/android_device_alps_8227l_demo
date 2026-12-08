# TWRP — Jancar JCAC10003 (Autochips AC8227L)

Arbre de recovery TWRP pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC Autochips **AC8227L** de la
famille MediaTek MT8127, 4 × Cortex-A7, GPU Mali-450, écran LVDS 1024 × 600). Nom stock : `8227L_demo`.
[English](README.en.md)

| Élément | Valeur |
|---|---|
| Manifeste | `minimal-manifest-twrp/platform_manifest_twrp_omni`, branche `twrp-9.0` |
| Noyau | **stock** V1.1.21R7 (3.18.79, 07/05/2024), celui de l'unité, `prebuilt/kernel` ([détail](prebuilt/README.md)) |
| Partitions | `recovery.fstab` (tirée du `recovery.fstab` et du scatter stock) |
| Thème | `landscape_mdpi` (1024 × 600), français par défaut |

## Construire
CI : `.github/workflows/build-twrp.yml` (onglet Actions, « Run workflow »). La compilation tourne dans un conteneur
Ubuntu 18.04 (outils de twrp-9.0) ; l'image est vérifiée (taille ≤ 16 Mio, adresses du `boot.img` stock) puis
publiée en prerelease `twrp-8227l-build-<n>`.

## Avant de flasher (non testé sur une unité)
- Sauvegarder toute l'eMMC (SP Flash Tool, onglet **Readback** uniquement) : liste prête dans
  [`scatter/`](scatter/README.md).
- Image sans signature Jancar : le LK peut la refuser si sa politique vérifie le recovery (écran rouge). Le démarrage
  normal n'est pas touché. « green » ne dit pas si le LK vérifie. Une TWRP non signée a démarré depuis `RECOVERY` sur
  une autre AC8227L (pas une Jancar).
- Démarrage avec l'`/init` du recovery stock V1.1.21R7 (l'init de TWRP bloque au coldboot avec le noyau stock) :
  [docs/RECOVERY.md](docs/RECOVERY.md), piège 16.
- Flash : SP Flash Tool, onglet Download, cocher **seulement** `RECOVERY`. Jamais Format All ni Firmware Upgrade.
- Compteur de démarrage du LK (metazone `0x101A2`) : remis à 0 par Android stock ; au-delà de 4 démarrages ratés, le
  LK lance la recovery.

## À vérifier sur l'unité
Couleurs (`TARGET_RECOVERY_PIXEL_FORMAT` non fixé), tactile GT928, luminosité, USB (adb / MTP), carte SD, clé USB.
