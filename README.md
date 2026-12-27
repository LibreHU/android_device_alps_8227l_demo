# LineageOS 17.1 — Jancar JCAC10003 (Autochips AC8227L)

*English: [README.en.md](README.en.md)*

Arbre LineageOS 17.1 (Android 10, sur le vendor Android 8.1 du stock) pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC
Autochips **AC8227L** de la famille MediaTek MT8127, 4 × Cortex-A7, Mali-450, écran LVDS 1024 × 600). Nom stock :
`8227L_demo`. Projet [LibreHU](https://github.com/LibreHU). **Non testé sur une unité.**

> **Branche `lineage-17.1` (Android 10, expérimentale)**, tirée de `lineage-16.0` le 12/12/2026.
> Différences avec la 16.0 :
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
| Construit | `boot.img` (noyau LibreHU + ramdisk LineageOS + menu de démarrage), `system.img`, zip TWRP signé (TWRP comprise) |
| Noyau | CI : **noyau LibreHU AC8227L, branche `main`** (release `latest-main`, `tools/ci/fetch_kernel.py`, depuis le 13/12/2026) : même vermagic `3.18.79+` et mêmes CRC que le stock, donc les modules Wi-Fi / BT du vendor stock se chargent. Build à la maison : `prebuilt/kernel` = noyau **stock** V1.1.21R7 ([détail](prebuilt/README.md)) |
| Vendor | partition **stock** de l'unité, jamais reconstruite (Android 8.1, Treble « VNDK-lite », politique SELinux 27.0) |
| Fichiers propriétaires | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32 bits (noyau stock) |
| Variante | `userdebug` (le LK ajoute `androidboot.selinux=permissive`) |

**Images publiées jusqu'au 22/12/2026 compris (`845c610` et avant) : ne pas les installer.** L'autoradio redémarre en
boucle avant Android : il manque à leur politique SELinux trois noms que celle du vendor stock utilise. Les pilotes du
vendor (écran, son, Wi-Fi, caméra) n'y trouvent pas non plus les bibliothèques Android 8.1 qu'il leur faut. Constat fait en
compilant les politiques comme l'autoradio et par simulation du chargeur de bibliothèques, pas sur une unité.

**Image du 23/12/2026 (`b80162c`) : ne pas l'installer.** Jamais essayée sur un autoradio, mais elle a les défauts de la
16.0 du même jour : pas d'image sur la dalle, Bluetooth qui se ferme. En plus, les codecs logiciels d'Android 10 (son et
vidéo) n'y démarrent pas. Corrigé dans l'image suivante.

**Image du 23/12/2026 au soir (`bc01b9a`) :** essayée sur un autoradio, l'écran affiche Android et le Bluetooth marche. Le Wi-Fi ne
s'allume pas, et LibreHU-service n'atteint ni la MCU ni la puce de son. Corrigé dans les images suivantes, pas encore
essayé sur un autoradio.

**Image du 25/12/2026 (`949a78c`) :** essayée sur un autoradio. Le service des codecs du vendor s'arrête à chaque démarrage ; Android Auto
et le Bluetooth restent figés, et le Wi-Fi Direct ne se rouvre pas une fois fermé. Corrigé dans l'image suivante, pas
encore essayé sur un autoradio.

## Ce que l'arbre reprend du stock
- Bluetooth côté voiture (musique et appels du téléphone, répertoire) et non côté téléphone : mêmes réglages et correctifs
  que la ROM AC8257 (`bluetooth/`, `overlay/packages/apps/Bluetooth`, `tools/lineage-patches`) ; le HAL audio stock a les
  clés `atc_hfp_enable`, `atc_hfp_set_sampling_rate` et `Set_BT_Phone_Volume`. Pas encore essayé ;
- barre de navigation d'Android : le vendor stock la coupe (`qemu.hw.mainkeys=1`), la ROM la remet (`PRODUCT_PRODUCT_PROPERTIES`, lu en dernier) ;
- trois domaines SELinux (`hal_dvr`, `hal_iap`, `hal_metalogo`) que la politique du vendor stock attend du système
  (`sepolicy/`). La CI refuse une image sans eux ([`tools/ci/check_vendor_policy.sh`](tools/ci/check_vendor_policy.sh)) ;
- une étiquette SELinux pour tous les fichiers du vendor stock, et un domaine pour chaque service de démarrage de la ROM
  (contrôlés par le même script) ; le démon de plantage MediaTek du vendor (`aee_aedv`) n'est pas lancé ;
- port de la MCU (`/dev/ttyMT1`) et sourdine de l'ampli (`/dev/gpios_ioctl`) réservés à LibreHU-service : groupe
  `oem_2950`, donné par sa seule autorisation signée `org.librehu.permission.MCU_PORT`
  (`librehu/permissions/librehu-mcu-port.xml`), et un type SELinux pour `/dev/gpios_ioctl`. La puce de son est sur
  `/dev/i2c-3`, déjà ouvert par le vendor stock : le service cherche laquelle il y a sur la carte à chaque démarrage ;
- Wi-Fi : le `wpa_supplicant` du vendor stock (Android 8.1) s'arrête s'il manque ses fichiers de `/data/misc/wifi`,
  qu'Android 9 et 10 ne créent plus ; la ROM les crée au démarrage (`rootdir/etc/init.librehu.wificonf.rc`). Il s'arrête
  aussi s'il démarre avant que `wlan0` existe, l'ordre d'Android 9 et 10 : la ROM reprend l'ordre d'Android 8.1
  (`tools/lineage-patches/frameworks_opt_net_wifi`, 0002). À confirmer sur un autoradio ;
- Wi-Fi Direct (Android Auto sans fil) : le `wpa_supplicant` 1.0 du vendor ne sait pas retirer cette interface. Android la
  laissait ouverte, puis refusait de la rouvrir ; il la reprend maintenant telle quelle, comme Android 8.1
  (`tools/lineage-patches/frameworks_opt_net_wifi`, 0003). Essayé sur PC, à confirmer sur un autoradio ;
- GPS : le programme `mnld` du vendor détruit deux fois le même verrou, ce qu'Android 9 et suivants punissent d'un arrêt. Il est lancé
  comme un programme Android 8.1 (`TARGET_PROCESS_SDK_VERSION_OVERRIDE`, réglage de LineageOS). Même remarque ;
- codecs : le service `android.hardware.media.omx@1.0-service` du vendor lit la liste d'appels système d'Android 10 avec sa
  bibliothèque d'Android 8.1, qui n'accepte qu'un `@include`. La liste n'en a plus qu'un, avec les mêmes appels permis
  (`tools/lineage-patches/frameworks_av`, 0004). La CI refuse une image que ce service ne peut pas lire. Même remarque ;
- les commandes `ioctl` des pilotes d'affichage, de mémoire graphique et du GPU sur `/proc` (`mtk_mdp_cmdq`, `M4U_device`,
  `ged`, `lk_env`) : Android 10 n'en laisse passer aucune sans liste (`sepolicy/private/vendor_proc_ioctl.te`) ;
- dossier `/jancar` à la racine de l'image system (`BOARD_ROOT_EXTRA_FOLDERS`) : sous Android 10 cette racine est en lecture
  seule et le vendor stock y monte la partition `jancar` ; sans lui, l'unité reste sur le logo. Contrôlé par la CI
  ([`tools/ci/check_mount_points.sh`](tools/ci/check_mount_points.sh)). Pareil pour `/protect_f` et `/protect_s`, vides sur la
  JCAC10003 : le vendor d'autres autoradios AC8227L y monte une partition (XY Auto 9520 : `PROTECT_F`) ;
- adresses et en-tête du `boot.img` stock, `os_version` 12.0.0 / correctif 2021-10 (TEE) ;
- `fstab.enableswap` du ramdisk stock (zram 1 Gio, appelé par le `init.ac8227l.rc` du vendor) ;
- droits et propriétés du `/init.jancar.rc` stock V1.1.21R7 (UART du MCU, `gpios_ioctl`, puce anti-copie, rétroéclairage, `i2c-1` / `i2c-2`, réglages sysfs, `/jancar/config`, logo, CarPlay Bluetooth, SpeedPlay) en groupe `system`, sans ses démons ni ses modes 0666 / 0777 ;
- calibration tactile d'usine au démarrage (`librehu_touchcal.sh` : matrice de `/jancar/config/pointercal*.xml` → `gt9xx_props`, comme `ivi-services` : `pointercal-<grand>x<petit>.xml` sauf en 1024x600, puis `pointercal.xml`) ;
- rotation de la dalle choisie à chaque démarrage (`librehu_rotation`, `tools/rotation`) : mot MetaZone `0x10033` de l'unité (comme le stock), sinon forme de l'écran, sinon 0 ; SurfaceFlinger et le tactile tournent d'autant (`tools/patch_lineage_sources.sh`) ; à la main : `setprop persist.librehu.display_rotation 90` puis redémarrer ;
- démarrage du Bluetooth (`tools/lineage-patches/system_bt`) : LineageOS envoie à toutes les puces une commande que le
  stock n'envoie pas (`0xFD53`) et attend la réponse sans limite de temps ; elle est retirée, comme dans AOSP. La puce n'a
  pas de Bluetooth LE et LineageOS s'arrêtait en la questionnant dessus : ces questions ont maintenant une réponse. Essayé
  avec une puce simulée (Bluetooth allumé puis éteint sans plantage) ; à confirmer sur une unité ;
- redémarrage du Bluetooth après un plantage : le service des messages (`MapClientService`) arrêté sans avoir démarré faisait
  replanter l'appli en boucle ; même code qu'Android 11 (`tools/lineage-patches/packages_apps_Bluetooth`, 0002) ;
- enregistreur de plantages MediaTek du vendor coupé (`init.librehu.nodump.rc`) : à chaque plantage il occupait un cœur
  pendant plusieurs minutes. Les rapports d'Android (`/data/tombstones`) restent ;
- images envoyées à la dalle (`tools/lineage-patches/frameworks_native`) : depuis Android 9, SurfaceFlinger demande au
  composeur d'afficher sans valider ; celui de ce vendor (Android 8.1) répond « pas d'erreur » sans rien envoyer. Chaque
  image est maintenant validée. Essayé avec la bibliothèque du vendor : 0 image sur 60 avant, 60 sur 60 après ;
- partition d'un autre autoradio dont le dossier n'existe pas ici (`tools/lineage-patches/system_core`) : elle est sautée et
  dite dans le journal (`No folder … in this system`), au lieu de bloquer Android sur l'animation de démarrage. Une partition
  dont le dossier existe (`/data`, `/cache`) arrête toujours le démarrage si elle est abîmée ;
- contrôle de l'image par la CI : chaque correctif de `tools/lineage-patches` doit être **dans les fichiers construits**,
  pas seulement dans les sources, et les bibliothèques de `vndk-27` doivent être les copies du stock ([`tools/ci/check_patches.sh`](tools/ci/check_patches.sh)) ;
- nœuds `/dev/backcardrv` et `/dev/video10` du `/ueventd.rc` stock (`ueventd.ac8227l.rc`) pour la caméra de recul du vendor ;
- remise à 0 du compteur de démarrages du LK après chaque démarrage (`mtz_bootok`, MetaZone `0x101A2`) ;
- écran qui reste allumé et pas d'écran de verrouillage (overlay de `SettingsProvider`, `librehu/boot/librehu_screen.sh` pour
  les autoradios déjà installés) : Android l'éteignait au bout de 60 secondes, et le tactile ne réveille pas cet autoradio ;
- pas de téléphonie sans modem (`librehu/boot/librehu_modem.sh`) : le vendor stock déclare une radio qui n'existe pas et
  l'appli Téléphone l'attendait sans fin ; à la main : `setprop persist.librehu.radio on`, puis redémarrer ;
- densité 160, nom d'appareil `8227L_demo`.

Pièges connus et différences avec l'AC8257 : [docs/RECOVERY.md](docs/RECOVERY.md).

## Android 10 sur un vendor 8.1
- `ro.vndk.lite=true` posé côté system (`system.prop`) : Pie l'écrit d'habitude dans le vendor.
- **Bibliothèques d'Android 8.1 pour le vendor stock** ([`vndk/vndk-27.mk`](vndk/vndk-27.mk)) : ses programmes ont été
  compilés avec le `/system` d'Android 8.1 et presque aucun ne se charge avec celui d'Android 10. Ils ont leurs propres
  copies dans `/system/lib/vndk-27` et `/system/lib/vndk-sp-27`, à part de celles du système : copie d'AOSP
  (`prebuilts/vndk/v27`, déjà dans les sources de LineageOS), et version du stock là où MediaTek l'a modifiée
  ([`proprietary-files-vndk27.txt`](proprietary-files-vndk27.txt)). Le chargeur les prend grâce à
  [`tools/lineage-patches/system_core`](tools/lineage-patches/system_core) (`ld.config.vndk_lite.txt`). Le vendor ne voit
  des bibliothèques du système qu'une liste exacte de noms : le chargeur préfère une bibliothèque déjà chargée, et un
  nom présent des deux côtés mélangeait deux versions d'Android (caméra perdue). La CI refuse une image où il manque une
  bibliothèque ou qui ouvre un tel nom ([`tools/ci/check_vendor_libs.sh`](tools/ci/check_vendor_libs.sh)). **Commencer
  quand même par la 15.1**, même version que le vendor.
- **Keymaster** : le keymaster 3.0 du vendor stock (TEE, `keystore.ac8227l.so`) se charge avec les bibliothèques
  ci-dessus et sert en premier, comme sous le système d'origine. `keymaster/` reste en secours : un keymaster logiciel
  (`SoftKeymasterDevice` + wrapper 3.0 de `keystore`, AOSP `android-9.0.0_r1`) dans `/system/lib/hw`, que le service
  vendor prend si le sien ne se charge pas.
- **Applis LibreHU** dans `/system/priv-app` (`librehu/`, APK téléchargés par `librehu/fetch_apks.sh`, lancé par la CI) :
  service, launcher, OTA, ViPER4Android, téléphone, FM, widgets, touches au volant, sources, Android Auto, CarPlay, avec la liste
  blanche de leurs permissions privilégiées (`ro.control_privapp_permissions=log` comme le stock) et
  `librehu_grants` ; ViPER4Android remplace AudioFX, son pilote est posé dans `/vendor` par le zip. KernelSU Next
  (version 32 bits de LibreHU), LibreHU Helper et Aurora Store : applis ordinaires installées au premier démarrage
  (`librehu_userapps`). Comme sur l'UJC201, les applis LibreHU et ViPER4Android ont le root de KernelSU d'office
  (`librehu/ksugrant`) ; un refus fait dans KernelSU Next est gardé, et toute autre appli s'y autorise à la main. Pas
  LibreHU Disc (pas de lecteur).
  Le service vient de son canal bêta, le seul qui connaît la JCAC10003 (`jancar-jc-8227l`, pas essayé sur une unité). Applis pour
  Android 9 : rien en 15.1.

## Construire
CI : `.github/workflows/lineage-build.yml`, lancée **à la main** (onglet Actions, « Run workflow »), conteneur
Ubuntu 18.04. Ce conteneur a **Python 3.6** : les outils que la CI y lance (`tools/bootmenu/mkboot.py`,
`tools/make_flashable_zip.py`, `tools/ci/*.py`) ne doivent rien utiliser de plus récent. Exemple : `gzip.compress(...,
mtime=0)` est de Python 3.8, `mkboot.py` passe par `gzip.GzipFile(mtime=0)` (builds du 13/12/2026 à 12 h 17 en échec
juste après `system.img`). Actions GitHub en versions Node 24 depuis le 14/12/2026 (`checkout@v5`, `cache@v5`,
`upload-artifact@v6`).

Depuis le 23/12/2026, la CI compile d'abord ce que LibreHU ajoute ou corrige (une erreur sort en quelques minutes), avec
un cache `ccache` de 20 Go. L'artefact `…-build-log` contient `build.log` et `build-info/` : révision exacte de chaque
source (`manifest.xml`), statistiques du cache, temps par fichier. Si un contrôle refuse les images, elles restent 3 jours
dans l'artefact `…-REFUSED-do-not-flash` pour chercher la cause : **ne pas les flasher**. Un deuxième lancement attend la
fin du premier.

À la maison :

```bash
repo init -u https://github.com/LineageOS/android.git -b lineage-17.1
```
Ajouter l'arbre (`device/alps/8227l_demo`, branche `lineage-17.1`) et le vendor (`vendor/jancar/8227l_demo`,
branche `main`) dans `.repo/local_manifests`, `repo sync`, puis :

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
Il corrige aussi les sources avec `tools/lineage-patches/` (correctifs de la ROM AC8257) : luminosité inversée du
pilote LED Jancar (`ro.librehu.backlight_inverted`, 0 = le plus clair), pas de scan Wi-Fi pendant un groupe Wi-Fi Direct, plantage SystemUI d'AOSP 10.
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

## Zip TWRP, menu de démarrage et mises à jour (OTA)
Chaque build de la CI (`lineage-build.yml`) publie tout seul (option `publish`, cochée d'office) la release `lineage-17.1-8227l-<date>-<sha>` :

| Fichier | Contenu |
|---|---|
| `LibreHU-LineageOS-17.1-8227l_demo-<date>-<sha>.zip` | zip TWRP : `system`, `boot` avec menu de démarrage, TWRP 8227L la plus récente |
| `boot-bootmenu.img` | `boot.img` + menu de démarrage LibreHU ([`tools/bootmenu`](tools/bootmenu)) |
| `boot-bootmenu-stockkernel.img` | même boot avec le noyau **stock** V1.1.21R7 : retour si le noyau LibreHU ne démarre pas |
| `system.img.zst` | image brute (SP Flash Tool, ou TWRP Installer › Image) |
| `build.prop`, `SHA256SUMS` | propriétés du build, sommes sha256 |

**Compatibilité TWRP b16.** Si un ancien ZIP indique `system ( bytes) larger than the partition`,
la taille de l’image manque. Ne pas reformater Data ni repartitionner pour ce message.
Le correctif issu de la 15.1 (`2873afd`) extrait les fichiers par nom exact, contrôle les tailles
et sélectionne un `dd` prenant en charge `conv=notrunc`. Les ZIP déjà signés restent inchangés.
Le test `python3 tools/flashable/test_install.py` utilise des fichiers factices et vérifie aussi
l’installation du pilote ViPER et le respect de `LibreHU/no-viper`.

Le menu a trois rendus natifs (1024 × 600, 1280 × 720, 1280 × 800). Il est compilé avec
[`build.sh --single`](https://github.com/LibreHU/android_kernel_autochips_AC8227L/tree/4aa66db66/tools/ac8227l/bootmenu)
pour le ramdisk LineageOS. Le démarrage sur chaque carte reste à valider.

Le zip ([`tools/make_flashable_zip.py`](tools/make_flashable_zip.py), installeur
[`tools/flashable/update-binary.sh`](tools/flashable/update-binary.sh)) :
1. refuse une autre unité : il faut la TWRP 8227L de LibreHU (`ro.librehu.twrp` = `8227L-…`) ou
   `ro.product.device` = `8227L_demo` ;
2. sauvegarde `BOOTIMG` et `RECOVERY` dans `LibreHU/backup` (mémoire interne) avant d'y écrire ;
3. écrit `system` par morceaux de 1 Gio et vérifie le SHA-256 de l’image entière relue ;
4. écrit `boot-bootmenu.img` sur `BOOTIMG` (noyau LibreHU et menu de démarrage, toujours) ;
5. écrit sa TWRP 8227L sur `RECOVERY` **seulement si elle est plus récente** que celle installée (numéro de build
   `8227L-b<N>`), puis la relit. Fichier `LibreHU/keep-recovery` sur la mémoire interne : TWRP jamais touchée ;
6. pose le pilote ViPER4Android RE (ViPERFX_RE 32 bits, `tools/fetch_viper.sh`) dans `/vendor/lib/soundfx` ;
   l'effet est déclaré par `/system/etc/audio_effects.conf` de la ROM ([`configs/`](configs/audio_effects.conf),
   lu par la libeffects du vendor 8.1). Fichier `LibreHU/no-viper` : pilote jamais touché ;
7. retire les applis du fabricant de `/vendor/app` (TXZ, EasyConnection, SpeedPlay, CarPlay Autochips, timacarnet,
   outils d'usine, MTKLogger), le RRO MediaTek de `/vendor/overlay` et les applis de `/jancar/oem/app`, **après**
   une sauvegarde relue dans `LibreHU/backup/vendor-cleanup-<date>` (avec `README.md` en anglais et `restore.sh`,
   [`tools/flashable/vendor-cleanup/`](tools/flashable/vendor-cleanup/README.md)). Pas de place ou copie
   différente : rien n'est retiré. Fichier `LibreHU/keep-vendor-apps` : rien n'est retiré. Les valeurs du RRO
   utiles à l'unité (barre de navigation, partage de connexion, Wi-Fi) sont dans l'overlay de la ROM. Pas de
   dm-verity sur `VENDOR` au 8227L (fstab : `wait`) : le démarrage n'en souffre pas ;
8. ne touche pas à `data`.

Menu de démarrage : programme du ramdisk (il devient `/init`, l'init de LineageOS devient `/init.stock`). Il marche
avec le noyau stock.

Signature : clés release de LibreHU si le secret `LIBREHU_ROM_KEYS_B64` du dépôt existe (posé le 13/12/2026 ;
[`tools/ci/use_release_keys.sh`](tools/ci/use_release_keys.sh)), sinon clés de test AOSP. Les notes de la release
disent lesquelles. Ce sont les mêmes clés que les ROM de l'UJC201 (AC8257). Avec les clés release :
- applis du système signées avec les clés de LibreHU (`platform`, `shared`, `media`…) ; la CI vérifie que
  `framework-res.apk` porte le certificat `platform` de LibreHU ;
- `otacerts.zip` (certificats que l'appli Mises à jour accepte) = la seule `releasekey` de LibreHU, vérifié par la CI ;
- zip signé en entier (`signapk -w`) avec `releasekey`.

Vérifier un zip téléchargé (Linux, WSL ou macOS). Une signature de zip entier n'est pas dans `META-INF/CERT.RSA` (il
n'y en a pas) : elle est à la fin du commentaire du zip, suivie d'un pied de 6 octets (début de la signature,
`0xffff`, taille du commentaire), là où `RecoverySystem.verifyPackage` la lit.

```bash
Z=LibreHU-LineageOS-<version>-8227l_demo-<date>-<sha>.zip
read -r SS FF CS <<<"$(tail -c 6 "$Z" | od -An -tu2 -v)"
tail -c "$SS" "$Z" | head -c $((SS-6)) | openssl pkcs7 -inform DER -print_certs | openssl x509 -noout -subject -fingerprint -sha256
```

`FF` doit valoir 65535. Attendu avec les clés release : `CN = LibreHU ROM releasekey`, empreinte SHA-256
`00:E0:EE:94:59:2E:E9:1E:F7:40:04:EF:5B:5D:AE:48:C2:E7:EF:C1:EC:30:37:22:7F:7C:48:F9:1D:01:82:1C` ; clés de test AOSP :
`A4:0D:A8:0A:59:D1:70:CA:A9:50:CF:15:C1:8C:45:4D:47:A3:9B:26:98:9D:8B:64:0E:CD:74:5B:A7:1B:F5:DC`.

Mises à jour : appli Updater de LineageOS, flux `updater.json` de la release `lineage-17.1-8227l-ota`
([`overlay/packages/apps/Updater`](overlay/packages/apps/Updater), [`tools/ci/publish_release.sh`](tools/ci/publish_release.sh)).
L'Updater ne propose qu'un build plus récent de la même version de LineageOS. Il vérifie la signature du zip avec les
certificats OTA du système installé (`RecoverySystem.verifyPackage`) : un build signé avec les clés de test ne
reçoit donc pas un build signé avec les clés release. Ce premier passage se fait dans TWRP, avec effacement de `data`
(les signatures des applis système changent).

## Débogage (premières builds, à retirer quand la ROM sera stable)
Demande du propriétaire (13/12/2026) : adb et un maximum de journaux tant que la ROM n'est pas stable.
- **adb dès le démarrage, sans autorisation** (`persist.sys.usb.config=adb`, `ro.adb.secure=0`) : quiconque branche
  l'USB de l'unité a un shell. `adb root` : à permettre dans les Options pour les développeurs (LineageOS 17.1 n'a plus
  de propriété pour ça).
- **logpersist** : tous les tampons de logcat (noyau compris, `ro.logd.kernel=true`, 4 Mio par tampon) gardés d'un
  démarrage à l'autre dans `/data/misc/logd/` (`adb shell logpersist.cat`, ou depuis TWRP).
- **`librehu_bootlog`** ([`debug/`](debug/librehu_bootlog.sh)) : à chaque démarrage, journal noyau du démarrage
  précédent (pstore `console-ramoops`, `pmsg-ramoops`, `/proc/last_kmsg`), dmesg, propriétés, logcat, tombstones dans
  `/data/misc/librehu/logs/boot-NNNNNN` (10 derniers), copiés dans `/sdcard/LibreHU/logs` : `adb pull /sdcard/LibreHU/logs`.
- **Pas de Rescue Party** (`persist.sys.disable_rescue=true`) : une boucle de démarrage ne demande pas d'effacer `/data`.

## Flasher
1. Sauvegarde complète : SP Flash Tool, onglet Readback ([`scatter/`](scatter/README.md)).
2. Flasher la TWRP 8227L de LibreHU (release `twrp-8227l-build-<N>`, branche `TWRP`), démarrer dessus.
3. Installer le zip (TWRP › Installer). Premier passage depuis le stock : effacer `data` et `cache`.

Sans TWRP : `boot-bootmenu.img` sur `BOOTIMG`, `system.img` sur `ANDROID`, avec SP Flash Tool
(Download, ces deux partitions seulement). **Jamais Format All ni Firmware Upgrade.**

Retour au stock : remettre `boot.img` et `system.img` de la sauvegarde.
