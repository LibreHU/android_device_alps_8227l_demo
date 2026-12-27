# LineageOS 15.1 — Jancar JCAC10003 (Autochips AC8227L)

*English: [README.en.md](README.en.md)*

Arbre LineageOS 15.1 (Android 8.1, comme le stock) pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC
Autochips **AC8227L** de la famille MediaTek MT8127, 4 × Cortex-A7, Mali-450, écran LVDS 1024 × 600). Nom stock :
`8227L_demo`. Projet [LibreHU](https://github.com/LibreHU). **Non testé sur une unité.**

Autre carte : **JAC_8229C2** (écran MIPI DSI 720 × 1280 monté en paysage, firmware V1.1.80R6) : le noyau LibreHU
r78 ou plus récent y est essayé (démarre, écran OK, 16/12/2026, avec le ramdisk stock de l'unité). **Cette ROM y démarre**
(image du 23/12/2026) ; ses fonctions n'y sont pas encore vérifiées une par une.

| Élément | Choix |
|---|---|
| Construit | `boot.img` (noyau LibreHU + ramdisk LineageOS + menu de démarrage), `system.img`, zip TWRP signé (TWRP comprise) |
| Noyau | CI : **noyau LibreHU AC8227L, branche `main`** (release `latest-main`, `tools/ci/fetch_kernel.py`, depuis le 13/12/2026) : même vermagic `3.18.79+` et mêmes CRC que le stock, donc les modules Wi-Fi / BT du vendor stock se chargent. Build à la maison : `prebuilt/kernel` = noyau **stock** V1.1.21R7 ([détail](prebuilt/README.md)) |
| Vendor | partition **stock** de l'unité, jamais reconstruite (Android 8.1, Treble « VNDK-lite », politique SELinux 27.0) |
| Fichiers propriétaires | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32 bits (noyau stock) |
| Variante | `userdebug` (le LK ajoute `androidboot.selinux=permissive`) |

**Images publiées jusqu'au 22/12/2026 compris (`5c308e5` et avant) : ne pas les installer.** L'autoradio redémarre en
boucle avant Android : il manque à leur politique SELinux trois noms que celle du vendor stock utilise. Il leur manque
aussi des bibliothèques que les pilotes du vendor chargent depuis `/system` (écran, Wi-Fi, GPS). Constat fait en
compilant les politiques avec l'outil de la ROM et par simulation du chargeur de bibliothèques, pas sur une unité.

**Première image corrigée : 23/12/2026 (`87e54e3`).** Mêmes contrôles réussis hors de l'unité, et elle démarre sur une
JAC_8229C2 ; aucun retour encore sur une carte au firmware V1.1.21R7. Première installation : *Format Data* dans TWRP.

**Défauts connus de `87e54e3`** : sur la dalle de 720 × 1280, image couchée et tactile décalé (la rotation n'était que dans le
tactile) ; le Bluetooth ne démarre pas ; la Galerie se ferme au démarrage.

**Image à prendre : 23/12/2026, `c36d91e`.** Elle contient les correctifs de ces défauts et met le Bluetooth côté voiture
(musique et appels du téléphone). Elle démarre sur un autoradio, image à l'endroit (23/12/2026). Pas encore de retour sur
la Galerie, le son, la radio et le GPS.

**Défaut connu de `c36d91e`** : le Bluetooth ne démarre pas (sa puce n'a pas de Bluetooth LE, LineageOS s'arrête en la
questionnant dessus). Corrigé dans les sources, pas encore dans une image publiée.

## Ce que l'arbre reprend du stock
- bibliothèques Android 8.1 que le vendor stock charge depuis `/system` : dossier `/system/lib/vndk-sp`
  ([`vndk/`](vndk/Android.mk)), `libion`, `libyuv`, `libxml2`, `libcurl`, interfaces HIDL du Wi-Fi et de l'USB
  (`device.mk`), construites par la ROM. La CI refuse une image où il en manque une
  ([`tools/ci/check_vendor_libs.sh`](tools/ci/check_vendor_libs.sh)) ;
- barre de navigation d'Android : le vendor stock la coupe (`qemu.hw.mainkeys=1`), la ROM la remet au démarrage ;
- trois domaines SELinux (`hal_dvr`, `hal_iap`, `hal_metalogo`) que la politique du vendor stock attend du système
  (`sepolicy/`). La CI refuse une image sans eux ([`tools/ci/check_vendor_policy.sh`](tools/ci/check_vendor_policy.sh)) ;
- une étiquette SELinux pour tous les fichiers du vendor stock, et un domaine pour chaque service de démarrage de la ROM
  (contrôlés par le même script) ; le démon de plantage MediaTek du vendor (`aee_aedv`) n'est pas lancé ;
- un type SELinux pour `/dev/gpios_ioctl` (sourdine de l'ampli, entrées vidéo), que LibreHU-service peut ouvrir ;
- adresses et en-tête du `boot.img` stock, `os_version` 12.0.0 / correctif 2021-10 (TEE) ; le service de clés du
  vendor donne la même version à la TEE, comme sous le stock (`tools/lineage-patches/system_keymaster`) ;
- `fstab.enableswap` du ramdisk stock (zram 1 Gio, appelé par le `init.ac8227l.rc` du vendor) ;
- droits et propriétés du `/init.jancar.rc` stock V1.1.21R7 (UART du MCU, `gpios_ioctl`, puce anti-copie, rétroéclairage, `i2c-1` / `i2c-2`, réglages sysfs, `/jancar/config`, logo, CarPlay Bluetooth, SpeedPlay) en groupe `system`, sans ses démons ni ses modes 0666 / 0777 ;
- calibration tactile d'usine au démarrage (`librehu_touchcal.sh` : matrice de `/jancar/config/pointercal*.xml` → `gt9xx_props`, comme `ivi-services` : `pointercal-<grand>x<petit>.xml` sauf en 1024x600, puis `pointercal.xml`) ;
- rotation de la dalle choisie à chaque démarrage (`librehu_rotation`, `tools/rotation`) : mot MetaZone `0x10033` de l'unité (comme le stock), sinon forme de l'écran, sinon 0 ; SurfaceFlinger et le tactile tournent d'autant (`tools/patch_lineage_sources.sh`) ; à la main : `setprop persist.librehu.display_rotation 90` puis redémarrer ;
- démarrage du Bluetooth (`tools/lineage-patches/system_bt`) : LineageOS envoie à toutes les puces une commande que le
  stock n'envoie pas (`0xFD53`) et attend la réponse sans limite de temps ; elle est retirée, comme dans AOSP. La puce n'a
  pas de Bluetooth LE et LineageOS s'arrêtait en la questionnant dessus : ces questions ont maintenant une réponse. Essayé
  avec une puce simulée (Bluetooth allumé puis éteint sans plantage) ; à confirmer sur une unité ;
- enregistreur de plantages MediaTek du vendor coupé (`init.librehu.nodump.rc`) : à chaque plantage il occupait un cœur
  pendant plusieurs minutes. Les rapports d'Android (`/data/tombstones`) restent ;
- Bluetooth côté voiture (musique et appels du téléphone, répertoire) et non côté téléphone : mêmes réglages et correctifs
  que les branches 16.0 et 17.1 et que la ROM AC8257 (`bluetooth/`, `overlay/packages/apps/Bluetooth`,
  `tools/lineage-patches`). À confirmer sur une unité ;
- caméras du vendor dans l'ancienne API d'Android (`tools/lineage-patches/frameworks_av`) : la caméra du HAL stock porte le
  numéro 5, les applis la cherchent au numéro 0 (la Galerie se fermait à chaque démarrage) ;
- `iptables-wrapper-1.0` et les autres programmes réseau que le vendor (`netdagent`) lance dans `/system/bin` ;
- partition d'un autre autoradio dont le dossier n'existe pas ici (`tools/lineage-patches/system_core`) : elle est sautée et
  dite dans le journal (`No folder … in this system`), au lieu de bloquer Android sur l'animation de démarrage. Une partition
  dont le dossier existe (`/data`, `/cache`) arrête toujours le démarrage si elle est abîmée ;
- contrôle de l'image par la CI : chaque correctif de `tools/lineage-patches` doit être **dans les fichiers construits**,
  pas seulement dans les sources ([`tools/ci/check_patches.sh`](tools/ci/check_patches.sh)) ;
- nœuds `/dev/backcardrv` et `/dev/video10` du `/ueventd.rc` stock (`ueventd.ac8227l.rc`) pour la caméra de recul du vendor ;
- remise à 0 du compteur de démarrages du LK après chaque démarrage (`mtz_bootok`, MetaZone `0x101A2`) ;
- écran qui reste allumé et pas d'écran de verrouillage (overlay de `SettingsProvider`, `librehu/boot/librehu_screen.sh` pour
  les autoradios déjà installés) : Android l'éteignait au bout de 60 secondes, et le tactile ne réveille pas cet autoradio ;
- pas de téléphonie sans modem (`librehu/boot/librehu_modem.sh`) : le vendor stock déclare une radio qui n'existe pas et
  l'appli Téléphone l'attendait sans fin ; à la main : `setprop persist.librehu.radio on`, puis redémarrer ;
- densité 160, nom d'appareil `8227L_demo`.

Pièges connus et différences avec l'AC8257 : [docs/RECOVERY.md](docs/RECOVERY.md).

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
repo init -u https://github.com/LineageOS/android.git -b lineage-15.1
```
Ajouter l'arbre (`device/alps/8227l_demo`, branche `lineage-15.1`) et le vendor (`vendor/jancar/8227l_demo`,
branche `main`) dans `.repo/local_manifests`, `repo sync`, puis :

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
Il corrige aussi les sources avec `tools/lineage-patches/` (correctifs de la ROM AC8257) : luminosité inversée du
pilote LED Jancar (`ro.librehu.backlight_inverted`, 0 = le plus clair).
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

Produit : `lineage.mk` (LineageOS 15.1 ne cherche que `device/*/8227l_demo/lineage.mk` après
`lunch lineage_8227l_demo` ; le nom `lineage_8227l_demo.mk` des branches 16.0 et suivantes donne « Can not locate
config makefile », 1er build de la CI). WebView : fichier Git LFS du projet `external/chromium-webview/prebuilt/arm`,
récupéré par la CI (Git LFS, sinon serveur LFS de GitHub) et vérifié (`unzip -t`).
Jack (compilateur Java d'Oreo) : la CI réactive TLSv1 / TLSv1.1 dans le `java.security` d'OpenJDK 8u372 du
conteneur (sinon « SSL error when connecting to the Jack server ») et lui donne 4 Go (`ANDROID_JACK_VM_ARGS`).

## Zip TWRP, menu de démarrage et mises à jour (OTA)
Chaque build de la CI (`lineage-build.yml`) publie tout seul (option `publish`, cochée d'office) la release `lineage-15.1-8227l-<date>-<sha>` :

| Fichier | Contenu |
|---|---|
| `LibreHU-LineageOS-15.1-8227l_demo-<date>-<sha>.zip` | zip TWRP : `system`, `boot` avec menu de démarrage, TWRP 8227L la plus récente |
| `boot-bootmenu.img` | `boot.img` + menu de démarrage LibreHU ([`tools/bootmenu`](tools/bootmenu)) |
| `boot-bootmenu-stockkernel.img` | même boot avec le noyau **stock** V1.1.21R7 : retour si le noyau LibreHU ne démarre pas |
| `system.img.zst` | image brute (SP Flash Tool, ou TWRP Installer › Image) |
| `build.prop`, `SHA256SUMS` | propriétés du build, sommes sha256 |

**Incident du 17/12/2026, ZIP `a47c3fd` sous TWRP b16.** Le message
`system ( bytes) larger than the partition (1610612736)` signale une taille manquante.
L’image et la partition font chacune 1 610 612 736 octets. L’échec intervient avant l’écriture
du système. Un formatage de Data effectué avant le sideload reste effectif. Conserver la sauvegarde.
Aucun repartitionnement ne corrige cette erreur.

L’installateur corrigé extrait les fichiers par nom exact (les jokers peuvent échouer silencieusement),
valide les métadonnées et compare les tailles avec une expression acceptée par le `awk` de TWRP.
Il vérifie la prise en charge de `conv=notrunc` avant toute écriture et utilise `toybox dd` sur b16.
Test local sur fichiers factices avec `python3 tools/flashable/test_install.py`.
Le ZIP déjà signé ne change pas lorsque le script du dépôt est corrigé.

Le menu de démarrage utilise les rendus natifs 1024 × 600, 1280 × 720 et 1280 × 800.
Le binaire `tools/bootmenu/bootmenu` vient du [noyau AC8227L à la révision 4aa66db66](https://github.com/LibreHU/android_kernel_autochips_AC8227L/tree/4aa66db66/tools/ac8227l/bootmenu).
Depuis ce répertoire du noyau, utiliser `sh build.sh --single /chemin/absolu/vers/bootmenu`.
Le ramdisk LineageOS possède son propre `init`. La compatibilité de l’affichage du menu ne valide
pas la ROM sur les cartes MIPI.

Le zip ([`tools/make_flashable_zip.py`](tools/make_flashable_zip.py), installeur
[`tools/flashable/update-binary.sh`](tools/flashable/update-binary.sh)) :
1. refuse une autre unité : il faut la TWRP 8227L de LibreHU (`ro.librehu.twrp` = `8227L-…`) ou
   `ro.product.device` = `8227L_demo` ;
2. sauvegarde `BOOTIMG` et `RECOVERY` dans `LibreHU/backup` (mémoire interne) avant d'y écrire ;
3. écrit `system` par morceaux de 1 Gio et vérifie le SHA-256 de l’image entière relue ;
4. écrit `boot-bootmenu.img` sur `BOOTIMG` (noyau LibreHU et menu de démarrage, toujours) ;
5. écrit sa TWRP 8227L sur `RECOVERY` **seulement si elle est plus récente** que celle installée (numéro de build
   `8227L-b<N>`), puis la relit. Fichier `LibreHU/keep-recovery` sur la mémoire interne : TWRP jamais touchée ;
6. retire les applis du fabricant de `/vendor/app` (TXZ, EasyConnection, SpeedPlay, CarPlay Autochips, timacarnet,
   outils d'usine, MTKLogger), le RRO MediaTek de `/vendor/overlay` et les applis de `/jancar/oem/app`, **après**
   une sauvegarde relue dans `LibreHU/backup/vendor-cleanup-<date>` (avec `README.md` en anglais et `restore.sh`,
   [`tools/flashable/vendor-cleanup/`](tools/flashable/vendor-cleanup/README.md)). Pas de place ou copie
   différente : rien n'est retiré. Fichier `LibreHU/keep-vendor-apps` : rien n'est retiré. Les valeurs du RRO
   utiles à l'unité (barre de navigation, partage de connexion, Wi-Fi) sont dans l'overlay de la ROM. Pas de
   dm-verity sur `VENDOR` au 8227L (fstab : `wait`) : le démarrage n'en souffre pas ;
7. ne touche pas à `data`.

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

Mises à jour : appli Updater de LineageOS, flux `updater.json` de la release `lineage-15.1-8227l-ota`
([`overlay/packages/apps/Updater`](overlay/packages/apps/Updater), [`tools/ci/publish_release.sh`](tools/ci/publish_release.sh)).
L'Updater ne propose qu'un build plus récent de la même version de LineageOS. Il vérifie la signature du zip avec les
certificats OTA du système installé (`RecoverySystem.verifyPackage`) : un build signé avec les clés de test ne
reçoit donc pas un build signé avec les clés release. Ce premier passage se fait dans TWRP, avec effacement de `data`
(les signatures des applis système changent).

## Débogage (premières builds, à retirer quand la ROM sera stable)
Demande du propriétaire (13/12/2026) : adb et un maximum de journaux tant que la ROM n'est pas stable.
- **adb dès le démarrage, sans autorisation, `adb root` permis** (`persist.sys.usb.config=adb`, `ro.adb.secure=0`,
  `persist.sys.root_access=2`) : quiconque branche l'USB de l'unité a un shell root.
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
