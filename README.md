# LineageOS 17.1 — Jancar JCAC10003 (Autochips AC8227L)

*English: [README.en.md](README.en.md)*

Arbre LineageOS 16.0 (Android 9, sur le vendor Android 8.1 du stock) pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC
Autochips **AC8227L** de la famille MediaTek MT8127, 4 × Cortex-A7, Mali-450, écran LVDS 1024 × 600). Nom stock :
`8227L_demo`. Projet [LibreHU](https://github.com/LibreHU). **Non testé sur une unité.**

> **Branche `lineage-17.1` (Android 10, expérimentale)**, tirée de `lineage-16.0` le 12/12/2026. Le texte ci-dessous
> décrit la 16.0 ; différences de la 17.1 :
> - `TARGET_FLATTEN_APEX := true` (noyau 3.18 sans dm-verity par APEX) ;
> - fuseblk : `TARGET_USES_PREBUILT_VENDOR_SEPOLICY` + `TARGET_HAS_FUSEBLK_SEPOLICY_ON_VENDOR` (mécanisme de
>   LineageOS 17.1, comme l'arbre AC8257), en plus de `tools/patch_lineage_sources.sh` ;
> - premier étage d'init d'Android 10 : il monte `system` d'après le fstab du DT (ODMDTBO du LK) puis bascule la racine
>   dessus ; Android 10 construit toujours `system.img` au format « racine » (pas de réglage) ;
> - politique vendor stock 8.1 : init d'Android 10 lit encore `nonplat_sepolicy.cil` et garde le mapping `27.0`
>   (vérifié dans `system/core/init/selinux.cpp` et `system/sepolicy` de lineage-17.1) ;
> - liste des permissions privilégiées d'Android 10 (`librehu/privileged-permissions-android10.txt`) ;
> - SELinux : les types des fichiers de `/system` ont l'attribut `system_file_type` (exigé par `sepolicy_tests` d'Android 10) ;
> - CI : même `lineage-build.yml`, sources `lineage-17.1`, releases `lineage-17.1-8227l-<date>-<sha>`.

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

## Propre à la 16.0 (Android 9 sur un vendor 8.1)
- `ro.vndk.lite=true` posé côté system (`system.prop`) : Pie l'écrit d'habitude dans le vendor.
- Les bibliothèques du vendor stock ont été compilées contre le `/system` d'Android 8.1. Celles qui utilisent
  `libgui` / `libui` / `libstagefright` (OMX, caméra, recul) peuvent manquer de symboles sous Android 9 : il faudra
  peut-être des bibliothèques de compatibilité (« shims »). **Commencer par la 15.1**, même version que le vendor.
- **Keymaster** : l'implémentation keymaster 3.0 du vendor stock demande `libkeymaster_staging`, retirée d'Android 9,
  et `keystore` attendrait sans fin le HAL déclaré par le manifest du vendor. `keymaster/` fournit un keymaster
  logiciel (`SoftKeymasterDevice` d'Android 9 + wrapper 3.0 de `keystore`, AOSP `android-9.0.0_r1`) dans
  `/system/lib/hw` : le service vendor le prend quand le sien ne se charge pas. Le keymaster TEE de Jancar
  (`keystore.ac8227l.so`) n'est pas utilisé.
- **Applis LibreHU** dans `/system/priv-app` (`librehu/`, APK téléchargés par `librehu/fetch_apks.sh`, lancé par la CI) :
  service, launcher, OTA, téléphone, FM, widgets, touches au volant, sources, Android Auto, CarPlay, avec la liste
  blanche de leurs permissions privilégiées (`ro.control_privapp_permissions=log` comme le stock) et
  `librehu_grants`. Pas ViPER4Android (pilote dans `/vendor`), ni LibreHU Disc, ni KernelSU (noyau stock 3.18).
  Le service n'a pas encore de profil MCU pour la JCAC10003. Applis pour Android 9 : rien en 15.1.

## Construire
CI : `.github/workflows/lineage-build.yml`, lancée **à la main** (onglet Actions, « Run workflow »), conteneur
Ubuntu 18.04. À la maison :

```bash
repo init -u https://github.com/LineageOS/android.git -b lineage-16.0
```
Ajouter l'arbre (`device/alps/8227l_demo`, branche `lineage-16.0`) et le vendor (`vendor/jancar/8227l_demo`,
branche `main`) dans `.repo/local_manifests`, `repo sync`, puis :

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

## Flasher (quand une image existera)
1. Sauvegarde complète : SP Flash Tool, onglet Readback ([`scatter/`](scatter/README.md)).
2. `boot.img` sur `BOOTIMG`, `system.img` sur `ANDROID` : TWRP (Installer › Image) ou SP Flash Tool (Download,
   ces deux partitions seulement). **Jamais Format All ni Firmware Upgrade.**
3. Effacer `data` et `cache` (TWRP) au premier passage depuis le stock.

Retour au stock : remettre `boot.img` et `system.img` de la sauvegarde.
