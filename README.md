# android_device_alps_8227l_demo

*English: [README.en.md](README.en.md)*

Arbres pour l'autoradio Jancar **JCAC10003** (Autochips **AC8227L**, famille MT8127 : 4 × Cortex-A7, Mali-450,
écran LVDS 1024×600, Android 8.1 stock, noyau 3.18). Projet [LibreHU](https://github.com/LibreHU).

Deux cartes connues sous ce nom : **JAC_829C1** (écran LVDS 1024 × 600, firmware V1.1.21R7 : la carte de référence)
et **JAC_8229C2** (écran MIPI DSI 720 × 1280 monté en paysage, firmware V1.1.80R6). Sur la JAC_8229C2, seul le noyau
LibreHU r78 ou plus récent est essayé, avec les fichiers de démarrage V1.1.80R6 de l'unité : démarre, écran OK
(16/12/2026). Détail et précautions : [scatter/README.md](scatter/README.md).

| Branche | Contenu |
|---|---|
| `main` | ce fichier et les outils SP Flash Tool ([`scatter/`](scatter/README.md)) |
| `TWRP` | arbre de recovery TWRP (noyau stock) + CI |
| `lineage-15.1`, `lineage-16.0` | arbres LineageOS (noyau stock, vendor stock) + CI |

Fichiers propriétaires : [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo).
Noyau en cours de reconstruction : [android_kernel_autochips_AC8227L](https://github.com/LibreHU/android_kernel_autochips_AC8227L).

## Recovery et pièges

[`docs/RECOVERY.md`](docs/RECOVERY.md) : démarrage vérifié, compteur de démarrages du LK, TEE, taille, différences
avec l'AC8257 (pas de pied AVB), dépôts existants.

## SP Flash Tool

[`scatter/`](scatter/README.md) : scatter pour une unité 2 Go / 64 Go et liste Readback prête à charger pour
sauvegarder toute l'eMMC avant d'essayer quoi que ce soit. **Jamais Format All ni Firmware Upgrade.**

## LK patché (expérimental)

[`tools/lkpatch/`](tools/lkpatch/README.md) : fabrique, depuis votre sauvegarde, un LK sans boucle de recovery, avec
fastboot par `adb reboot bootloader` et déverrouillage sans touche ni effacement. Aussi dans le navigateur :
[librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html).
