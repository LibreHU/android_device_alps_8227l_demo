# LineageOS 15.1 — Jancar JCAC10003 (Autochips AC8227L)

*English: [README.en.md](README.en.md)*

Arbre LineageOS 15.1 (Android 8.1, comme le stock) pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC
Autochips **AC8227L** de la famille MediaTek MT8127, 4 × Cortex-A7, Mali-450, écran LVDS 1024 × 600). Nom stock :
`8227L_demo`. Projet [LibreHU](https://github.com/LibreHU). **Non testé sur une unité.**

| Élément | Choix |
|---|---|
| Construit | `boot.img` (noyau stock + ramdisk LineageOS) et `system.img` |
| Noyau | **stock** V1.1.21R7 (3.18.79), même firmware que le vendor stock (ses modules Wi-Fi / BT en ont besoin), `prebuilt/kernel` ([détail](prebuilt/README.md)) |
| Vendor | partition **stock** de l'unité, jamais reconstruite (Android 8.1, Treble « VNDK-lite », politique SELinux 27.0) |
| Fichiers propriétaires | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32 bits (noyau stock) |
| Variante | `userdebug` (le LK ajoute `androidboot.selinux=permissive`) |

## Ce que l'arbre reprend du stock
- adresses et en-tête du `boot.img` stock, `os_version` 12.0.0 / correctif 2021-10 (TEE) ;
- `fstab.enableswap` du ramdisk stock (zram 1 Gio, appelé par le `init.ac8227l.rc` du vendor) ;
- droits et propriétés du `/init.jancar.rc` stock V1.1.21R7 (UART du MCU, `gpios_ioctl`, puce anti-copie, rétroéclairage, `i2c-1` / `i2c-2`, réglages sysfs, `/jancar/config`, logo, CarPlay Bluetooth, SpeedPlay) en groupe `system`, sans ses démons ni ses modes 0666 / 0777 ;
- calibration tactile d'usine au démarrage (`librehu_touchcal.sh` : matrice de `/jancar/config/pointercal*.xml` → `gt9xx_props`, comme `ivi-services`) ;
- nœuds `/dev/backcardrv` et `/dev/video10` du `/ueventd.rc` stock (`ueventd.ac8227l.rc`) pour la caméra de recul du vendor ;
- remise à 0 du compteur de démarrages du LK après chaque démarrage (`mtz_bootok`, MetaZone `0x101A2`) ;
- densité 160, nom d'appareil `8227L_demo`.

Pièges connus et différences avec l'AC8257 : [docs/RECOVERY.md](docs/RECOVERY.md).

## Construire
CI : `.github/workflows/lineage-build.yml`, lancée **à la main** (onglet Actions, « Run workflow »), conteneur
Ubuntu 18.04. À la maison :

```bash
repo init -u https://github.com/LineageOS/android.git -b lineage-15.1
```
Ajouter l'arbre (`device/alps/8227l_demo`, branche `lineage-15.1`) et le vendor (`vendor/jancar/8227l_demo`,
branche `main`) dans `.repo/local_manifests`, `repo sync`, puis :

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

Produit : `lineage.mk` (LineageOS 15.1 ne cherche que `device/*/8227l_demo/lineage.mk` après
`lunch lineage_8227l_demo` ; le nom `lineage_8227l_demo.mk` des branches 16.0 et suivantes donne « Can not locate
config makefile », 1er build de la CI). WebView : fichier Git LFS du projet `external/chromium-webview/prebuilt/arm`,
récupéré par la CI (Git LFS, sinon serveur LFS de GitHub) et vérifié (`unzip -t`).
Jack (compilateur Java d'Oreo) : la CI réactive TLSv1 / TLSv1.1 dans le `java.security` d'OpenJDK 8u372 du
conteneur (sinon « SSL error when connecting to the Jack server ») et lui donne 4 Go (`ANDROID_JACK_VM_ARGS`).

## Flasher (quand une image existera)
1. Sauvegarde complète : SP Flash Tool, onglet Readback ([`scatter/`](scatter/README.md)).
2. `boot.img` sur `BOOTIMG`, `system.img` sur `ANDROID` : TWRP (Installer › Image) ou SP Flash Tool (Download,
   ces deux partitions seulement). **Jamais Format All ni Firmware Upgrade.**
3. Effacer `data` et `cache` (TWRP) au premier passage depuis le stock.

Retour au stock : remettre `boot.img` et `system.img` de la sauvegarde.
