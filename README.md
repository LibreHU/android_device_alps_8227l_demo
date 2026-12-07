# TWRP — Jancar JCAC10003 (Autochips AC8227L)

Arbre de recovery TWRP pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC Autochips **AC8227L** de la
famille MediaTek MT8127, 4 × Cortex-A7, GPU Mali-450, écran LVDS 1024 × 600). Nom stock : `8227L_demo`.
[English](README.en.md)

| Élément | Valeur |
|---|---|
| Manifeste | `minimal-manifest-twrp/platform_manifest_twrp_omni`, branche `twrp-9.0` |
| Noyau | **stock** V1.1.80R6 (3.18.79, 18/11/2025), `prebuilt/kernel` ([détail](prebuilt/README.md)) |
| Partitions | `recovery.fstab` (tirée du `recovery.fstab` et du scatter stock) |
| Thème | `landscape_mdpi` (1024 × 600), français par défaut |

## Construire
CI : `.github/workflows/build-twrp.yml` (onglet Actions, « Run workflow »). La compilation tourne dans un conteneur
Ubuntu 18.04 (outils de twrp-9.0) ; l'image est vérifiée (taille ≤ 16 Mio, adresses du `boot.img` stock) puis
publiée en prerelease `twrp-8227l-build-<n>`.

## Avant de flasher (non testé sur une unité)
- Sauvegarder au moins `RECOVERY`, `BOOTIMG`, `NVRAM`, `PRO_INFO`, `PROTECT_F`, `PROTECT_S`, `METAZONE`
  (SP Flash Tool, onglet **Readback** uniquement).
- Le LK stock est en démarrage vérifié (« green » = verrouillé) : une image non signée par Jancar peut être refusée
  (écran rouge). Le démarrage normal n'est pas touché.
- Flash : SP Flash Tool, onglet Download, cocher **seulement** `RECOVERY`. Jamais Format All ni Firmware Upgrade.
- Compteur de démarrage du LK (metazone `0x101A2`) : remis à 0 par Android stock ; au-delà de 4 démarrages ratés, le
  LK lance la recovery.

## À vérifier sur l'unité
Couleurs (`TARGET_RECOVERY_PIXEL_FORMAT` non fixé), tactile GT928, luminosité, USB (adb / MTP), carte SD, clé USB.
