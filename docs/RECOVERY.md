# Recovery, TWRP et pièges — JCAC10003 (AC8227L)

*English: [RECOVERY.en.md](RECOVERY.en.md)*

Ce qu'il faut savoir avant de flasher un recovery ou une ROM sur l'unité. Déductions des images stock (V1.1.80R6
et V1.1.21R7), du LK stock lu par analyse statique ([`docs/LK.md`](https://github.com/LibreHU/android_kernel_autochips_AC8227L/blob/main/docs/LK.md)
du dépôt noyau) et d'une unité en marche. **Rien n'a encore été flashé sur une unité.**

## En bref

| Sujet | AC8257 (UJC201, pour comparer) | AC8227L (JCAC10003) |
|---|---|---|
| Vérification des images | AVB 2.0 : `vbmeta` chaîne `recovery` (clé Jancar) ; TWRP doit garder le **pied AVB du recovery stock** | **pas d'AVB**, pas de `vbmeta` : démarrage vérifié MediaTek v1, signature de 256 octets après l'image (inutile pour nous) |
| Pied (footer) à recopier | oui (sinon boucle de démarrage) | **non** |
| En-tête `KERNEL` (mkimg) du noyau | — | facultatif : le LK accepte les deux |
| Ramdisk | — | **gzip seulement** (noyau stock : `CONFIG_RD_GZIP` seul) ; image ≤ **16 Mio** |
| system-as-root | oui | **non** : en-tête boot v0, ramdisk séparé, `system` et `vendor` montés tôt d'après le fstab du DT (ODMDTBO) |
| Binder | 64 bits | **32 bits** (`CONFIG_ANDROID_BINDER_IPC_32BIT=y`) |

## Pièges

1. **Démarrage vérifié « green »** : l'unité annonce `androidboot.verifiedbootstate=green`. Si le LK est verrouillé
   et que sa politique vérifie `recovery`, une image non signée par Jancar s'arrête sur l'écran rouge. Le démarrage
   normal (`BOOTIMG`) n'est pas touché : on essaie **d'abord le recovery seul**. Écran rouge = remettre
   `recovery.img` stock (SP Flash Tool, Download, `RECOVERY` seul). Des TWRP tournent sur d'autres autoradios
   AC8227L (fils XDA plus bas), ce qui laisse penser que la vérification n'y est pas imposée ; une TWRP non signée
   (sans les 256 octets de signature du stock) a démarré depuis `RECOVERY` sur une autre unité AC8227L (pas une
   Jancar, autre LK). « green » ne prouve rien : les images stock sont signées, donc vertes dans tous les cas.
2. **Compteur de démarrages du LK** (MetaZone `0x101A2`) : +1 à chaque démarrage, et au-delà de 4 le LK lance le
   recovery. Le stock le remet à 0 une fois Android démarré. Une ROM qui ne le fait pas finit dans le recovery au
   6ᵉ démarrage : la ROM LibreHU le remet à 0 (`mtz_bootok`, branches `lineage-*`). **Sauf** les images jusqu'au
   17/12/2026 inclus (l'outil ne remettait rien à 0) et, en 15.1, celles d'avant `87e54e3` du 23/12/2026 (l'outil n'y
   est pas).
3. **TEE / keymaster** : le LK passe à la TEE l'`os_version` et le niveau de correctif de l'en-tête. TWRP et la ROM
   reprennent ceux du stock (`12.0.0`, `2021-10`, valeur `0x1800015a`), vérifiés par la CI, pour ne pas changer la
   protection anti-retour de la TEE.
4. **Taille** : `RECOVERY` et `BOOTIMG` font 16 Mio et le noyau stock ne décompresse que le gzip. TWRP retire les
   polices CJK, python3, nano, bash et tzdata (le français reste).
5. **Mémoire réservée** : le preloader cherche les nœuds `reserved-memory` du DT du `boot.img` pour charger l'ARM2,
   et s'arrête (« bad dts info ») s'il en manque un. Le noyau stock les a ; un noyau maison doit les garder.
6. **ODMDTBO** : le LK applique la surcouche `ODMDTBO` au DT du noyau ; un label manquant fige l'écran avant le
   noyau. Le noyau stock convient ; notre noyau a les 25 labels.
7. **Ligne de commande** : le LK ajoute toujours `androidboot.selinux=permissive` et
   `androidboot.veritymode=disabled` (effet seulement sur une ROM `userdebug` / `eng`).
8. **`/data`** : `encryptable=footer` (non chiffré par défaut). TWRP réserve les 16 Kio de fin (`length=-16384`)
   pour que le chiffrement reste possible après un formatage.
9. **`init.rc` du stock modifié par Jancar** : zygote lancé tôt (`class core`), import de `/init.jancar.rc`
   (V1.1.21R7 : fichier du ramdisk, absent du vendor) ou de `/vendor/etc/init/init.jancar.rc` (V1.1.80R6 : chargé de
   toute façon, dossier `/vendor/etc/init`), service
   `flash_recovery` coupé (le stock ne réécrit donc pas le recovery), bloc adb `android_usb` générique commenté (le
   `init.ac8227l.usb.rc` du vendor gère l'USB).
10. **Noyau stock** : pas de `CONFIG_CPUSETS` (Android le supporte, avec des erreurs dans le journal), pas de F2FS,
    pas de chiffrement ext4 par fichier.
11. **SP Flash Tool** : V5.2404 ignore une liste `readback_ui_bak.xml` faite à la main pour MT8127 ; les lignes
    ajoutées dans l'onglet Readback marchent (voir [`scatter/`](../scatter/README.md)). Le scatter doit garder
    l'adresse `0xffff0000` de `sgpt`, et `preloader.bin` doit être à côté. **Jamais Format All ni Firmware
    Upgrade.**
12. **Mise à jour USB du LK** : le LK sait flasher depuis une clé USB (`jac.upd` + scatter) les partitions
    `is_upgradable`, sans vérification de signature. C'est une voie de secours, mais aussi un risque : elle peut
    réécrire le preloader et la GPT.
13. **Noyau et vendor du même firmware** : les modules Wi-Fi, BT, GPS et FM sont dans `/vendor/lib/modules`, et le
    noyau a `CONFIG_MODVERSIONS=y` : un module ne se charge qu'avec le noyau du firmware pour lequel il a été
    compilé. Les noyaux V1.1.21R7 (mai 2024) et V1.1.80R6 (novembre 2025) diffèrent. La ROM prend donc le noyau du
    firmware du vendor de l'unité (V1.1.21R7 dans les branches `lineage-*`). Mesuré le 08/12/2026 : le noyau
    V1.1.80R6 refuse 3 symboles des modules V1.1.21R7 (`wake_up_process`, `set_user_nice`, `sched_setscheduler` :
    `struct task_struct` différente). TWRP ne charge pas de module ; il prend quand même le noyau V1.1.21R7 depuis
    le 08/12/2026, celui que l'unité fait tourner (même DT final : ODMDTBO de l'unité appliqué aux deux DTB).
14. **Firmware stock et sécurité** : le `/init.jancar.rc` du ramdisk stock ouvre adb sur le réseau (port 5555), passe
    SELinux en permissif une fois Android démarré (`setenforce 0`) et met plusieurs périphériques en 0777. La ROM
    LibreHU reprend les droits et propriétés utiles (UART du MCU, `gpios_ioctl`, puce anti-copie, rétroéclairage,
    `i2c-1` / `i2c-2`, réglages sysfs Jancar, fichiers de `/jancar/config`, logo, CarPlay Bluetooth, SpeedPlay) avec
    le groupe `system` au lieu des modes 0666 / 0777, et les nœuds `/dev/backcardrv` et `/dev/video10` du
    `/ueventd.rc` stock (`ueventd.ac8227l.rc`, 0660 `system`) : sans eux, la caméra de recul du vendor stock ne les
    ouvre pas.
15. **Partitions vides de l'unité V1.1.21R7** : `PROTECT_F`, `PROTECT_S`, `EXPDB`, `KB`, `DKB` sont entièrement à
    zéro (jamais formatées ; le fstab stock ne monte pas `PROTECT_F` / `PROTECT_S`), `seccfg` aussi. TWRP les
    sauvegarde en image brute (`PROTECT_F`, `PROTECT_S`, et `FRP` = `/persistent`), pas en ext4.
16. **Coldboot de l'init de TWRP** (essai sur une autre unité AC8227L, pas une Jancar, novembre 2026, TWRP
    3.7.0 9.0 avec le noyau stock de cette unité) : l'`/init` construit avec TWRP lance le noyau et init, puis
    ueventd s'arrête pendant la régénération des uevents, juste après `/sys/devices/odm` ; init abandonne au bout de
    ~60 s (`/dev/.coldboot_done`). Un `recv` non bloquant n'y change rien. Avec l'`/init`, l'`init.rc` et le
    `ueventd.rc` du recovery stock à la place (le reste de TWRP gardé), le coldboot passe en ~3 s, ADB et le tactile
    marchent. La cause exacte côté noyau n'est pas trouvée. Cet arbre fait pareil depuis le 08/12/2026 :
    `tools/twrp/stock_init.py` (étape CI) met l'`/init` et le `ueventd.rc` du recovery stock V1.1.21R7
    (`prebuilt/`) et `recovery/stock-init/init.rc` (`init.rc` stock : `PATH` / `LD_LIBRARY_PATH` vers `/sbin`, sans
    le lien `/etc` → `/system/etc` pour garder le fstab de TWRP, sans le service `charger` « critical »). Même
    `sepolicy` version 30 que le stock.
17. **Protection d'écriture logicielle de l'eMMC** (pilote `msdc` du noyau stock, lu dans le noyau stock le
    08/12/2026) : quand `/sys/kernel/debug/mmc0/sw_wp_en` vaut 1, le noyau refuse (`write protect violation`) les
    écritures et les effacements dans les partitions marquées `RO` de sa table interne : `pgpt`, `PRO_INFO`, `LK`,
    `TEE1`, `TEE2`, `ARM2`, `BOOTIMG`, `RECOVERY`, `ODMDTBO`, `VENDOR`, `ANDROID` (system). Rien n'est écrit dans
    l'eMMC (pas les groupes de protection de la puce) : la valeur repart à 0 à chaque démarrage, et c'est le
    `init.ac8227l.rc` du vendor stock qui la met à 1 (`on fs`, après `mount_all`). Donc :
    - **SP Flash Tool** : pas concerné (le noyau ne tourne pas) ;
    - **TWRP** : rien à faire (le rc du vendor n'est pas lancé, valeur 0 ; debugfs n'est pas monté, d'où le fichier
      absent vu sur l'autre unité) ;
    - **depuis Android stock** (adb root, `dd` vers `RECOVERY` ou `BOOTIMG`) : `echo 0 > /sys/kernel/debug/mmc0/sw_wp_en`,
      `dd`, `sync`, vérifier le hachage de toute la partition, puis `echo 1` (ou redémarrer). L'`adbd` du recovery
      stock sait aussi la couper (`set_sw_wp_state`).
18. **Noms des fichiers SELinux pour l'init stock 8.1** (essai sur la JCAC10003 le 12/12/2026, builds 1 à 7 :
    écran noir puis redémarrage, avec le noyau stock comme avec le noyau LibreHU) : l'`/init` du recovery stock
    (Android 8.1) cherche `/plat_file_contexts` + **`/nonplat_file_contexts`** et `/plat_property_contexts` +
    **`/nonplat_property_contexts`** ; TWRP 9.0 nomme les seconds `vendor_*`. `/proc/last_kmsg` : `selinux:
    selinux_android_file_context: Error getting file context handle (No such file or directory)` puis `init: panic:
    rebooting to bootloader` à 4,8 s, avant même le premier marqueur `[librehu-twrp]`. `tools/twrp/stock_init.py`
    copie chaque `vendor_*contexts` en `nonplat_*contexts` et refuse une image sans eux.
    **Vérifié sur l'unité le 12/12/2026** : la build 7 ainsi corrigée (`twrp_8227l_b7fix.img`, noyau stock) démarre ;
    premier TWRP qui fonctionne sur la JCAC10003.
19. **Touches de façade sans effet** (b7fix, 12/12/2026) : sur la JCAC10003 les touches de façade et la molette
    ne sont pas câblées au SoC (`mtk-kpd` ne reçoit rien) mais au MCU, qui envoie la valeur ADC brute de chaque
    appui en trame `20` (canal 3 = façade, canal 2 = molette). C'est Android (`ivi-services`) qui traduit ces valeurs
    avec la table apprise en usine, `/jancar/config/ivi-studykey.ini`. La table de `jacfix` était vide : aucun appui
    ne devenait une touche. Correctif : table par défaut tirée de l'`ivi-studykey.ini` de l'unité (`/etc/jac8227l_keys.conf`,
    détail dans le [README](../README.md)), un clic par cran de molette. Clé Jancar = `(répétition << 24) |
    (canal << 16) | (max << 8) | min` ; façade : appui si `min ≤ octet 1 ≤ max`, 255 = relâché ; molette : octet 1 =
    max et octet 2 = min.
20. **Lecture de fichiers dans TWRP 9.0** (build 9, 12/12/2026 : « pas de temp cpu ») : `TWFunc::read_file(fichier,
    string&)` de TWRP 9.0 fait `file >> results` et ne lit que le **premier mot** ; TWRP 12.1 (UJC201) lit toutes les
    lignes. Les patchs repris de l'UJC201 lisaient ainsi `CPU:` au lieu de `CPU: 40 °C` (barre d'état), `K` au lieu de
    la ligne de `/tmp/twpopup` (fenêtres vides) et `2024-05-07` au lieu de la date et de l'heure de `/tmp/mcu_time`
    (horloge jamais réglée sur le MCU). Correctif (`apply_twrp_patches_8227l.py`) : lecture du fichier entier
    (`istreambuf_iterator`). Vérifié par un essai `g++` avec les contenus réels (ancienne lecture : `CPU:`, `K`,
    `sscanf` = 3 ; nouvelle : lignes entières, `sscanf` = 7).
21. **Luminosité inversée** (build 10, 13/12/2026, retour de l'utilisateur) : le pilote LED Jancar du noyau (stock et
    LibreHU, `drivers/leds/led-core.c` reconstruit du stock) place chaque valeur dans `bas + valeur × (haut − bas) / 255`
    avec `haut = 255 − min_brightness × 2,55` et `bas = 255 − max_brightness × 2,55` : **0 = le plus clair, 255 = le plus
    sombre**. TWRP écrivait directement dans `lcd-backlight`, donc le curseur marchait à l'envers (et l'écran
    s'éclairait à fond quand TWRP « l'éteint » en écrivant 0). Correctif, comme le `touchfix` de l'UJC201 :
    `TW_BRIGHTNESS_PATH := "/tmp/twbl"` (créé par l'init avant TWRP, sinon TWRP reprend `lcd-backlight`), `jacfix`
    écrit `255 − valeur` dans `lcd-backlight` (150 ms) ; touches Luminosité +/- sur `/tmp/twbl` ; défaut 180. Essai
    `qemu-arm` : 180 → 75, 255 → 0, 0 → 255.

## Repris du TWRP UJC201 / AC8257 (08/12/2026)

- **Calibration tactile** au démarrage de TWRP (`/sbin/librehu_touchcal.sh`, service `librehu_touchcal`) : comme
  `librehu_touchcal` de la ROM AC8257 et `ivi-services` du stock, la matrice `A B C D E F Div` du nœud de la dalle
  (19 premiers caractères de `/proc/gt9xx_config`) est écrite dans `gt9xx_props` (la partition `jancar` est montée en
  lecture seule dans `/tmp` le temps de la lire). Fichiers dans l'ordre d'`ivi-services` (même code sur AC8227L) :
  `pointercal-<grand>x<petit>.xml` sauf en 1024x600, puis `pointercal.xml` ; taille de `fb0/modes`, sinon 1024x600.
  Sans elle, le tactile peut être inversé ou hors de l'écran.
- **Version de l'image** : `adb shell getprop ro.librehu.twrp` = `8227L-b<run>-<commit>` (aussi affichée par TWRP).
- **Menu de démarrage** : `/sbin/bootmenu --test` l'affiche dans TWRP ([`tools/bootmenu`](../tools/bootmenu/README.md)).
- **Dalle MIPI portrait montée en paysage** (720 × 1280 ou 800 × 1280, carte JAC_8229C2, comme l'UJC201), ajouté
  le 16/12/2026, **pas encore essayé** : `librehu_rotation` ([`tools/rotation`](../tools/rotation), même source que les
  branches ROM, compilé en ARM32) pose `persist.twrp.rotation` au démarrage (mot MetaZone `0x10033` de l'unité comme
  `rotationd` du stock, sinon forme du framebuffer : portrait = 90, sinon 0) ; TWRP 9.0 tourne l'image et met le
  thème à l'échelle. Le tactile n'est pas tourné par TWRP 9.0 : `/sbin/touchrot` ([`tools/touchrot`](../tools/touchrot/touchrot.c))
  capture `mtk-tpd` et renvoie les points tournés sur un périphérique uinput `jac-touch-rot` (calibration d'usine
  `pointercal-<grand>x<petit>.xml` si `librehu_touchcal` l'a écrite, sinon coordonnées brutes 1024 × 600 X inversé
  comme l'UJC201) ; il s'arrête tout de suite sur une dalle 1024 × 600. Journal : `/tmp/touchrot.log`. Le noyau
  LibreHU doit avoir le pilote MIPI `nt35532_fhd_dsi_vdo_truly` (noyau `3da995cfb` et suivants).
- **Pas repris**, propre à l'UJC201 : zone de touches sur la dalle, rétroéclairage
  inversé, tensions ADC, thème hdpi, BCB sur `para`, images brutes d'une autre taille (boot 10 / 32 Mio), zips
  LibreHU dans l'image (la partition RECOVERY fait 16 Mio).

## Ajouts du 12/12/2026 (repris du TWRP UJC201, adaptés à la JCAC10003)

| Ajout | Détail |
|---|---|
| Deux images | `twrp_8227l.img` (noyau stock V1.1.21R7) et `twrp_8227l_librehu_kernel.img` (même TWRP, noyau LibreHU AC8227L de `latest-main`, `clk_ignore_unused` ; ce noyau démarre Android depuis RECOVERY avec écran et tactile depuis r56). Essayer l'une, puis l'autre si l'écran reste noir. |
| MCU Jancar (`/sbin/jacfix`, [`tools/jacfix`](../tools/jacfix/jacfix.c)) | port ARM32 du `touchfix` UJC201 sans la partie tactile : MCU JAC_V1 sur `/dev/ttyMT1` à 115200 bauds (port vu par `lsof` sous le stock) ; envoie seulement PC_READY (`1F 01`, comme Android à chaque démarrage) jusqu'à la première trame reçue ; lit ACC (`00`), version (`0A`), date et heure (`09`), touches (`20`) ; frein à main, feux et boîtier CAN (`04`, `0B`, `10`) seulement si la MCU les envoie (variante JCST, même code que la MCU de l'AC8257). Jamais `80` (chargeur) ni `0E` (reset). Journaux : `/tmp/jacfix.log`, `/tmp/mcu.log`. |
| Ligne d'état | en haut de TWRP : `CPU: 45 °C` à gauche (fichier `/tmp/twcpu`, patch 1 de `tools/twrp/apply_twrp_patches_8227l.py`), `ACC ON   HB --   LIGHTS --` à droite (propriété `jac.car`, thème ; marqueur `/etc/jacfix_carstatus`). |
| Horloge | réglée sur l'heure du MCU (trame `09`, heure locale, convertie dans le fuseau de TWRP). |
| Touches de façade, molette, volant | trame MCU `20` → périphérique `jac8227l-keys` → touches TWRP. Façade et molette : table d'usine de l'unité dans `/etc/jac8227l_keys.conf` (piège 19). Volant : `wheelkeys learn` (Advanced > Touches : apprentissage, terminal ou adb) l'apprend dans `/data/media/0/TWRP/jac8227l_keys.conf` ; `wheelkeys show` montre la table et les dernières trames. Advanced > Touches : volant activé / désactivé (`wheelkeys toggle`) coupe les canaux 5, 6 et 7 (fichier `/data/media/0/TWRP/jac8227l_keys.off`, ou `/tmp` sans `/data`) ; la façade, la molette et la télécommande restent actives. Advanced > Touches : revenir à la table par défaut (`wheelkeys reset`) supprime la table apprise. |
| Navigation aux touches | cadre sur l'élément actif, flèches / VOL+ VOL- / OK (touches apprises ou clavier USB) : code `keynav` de l'UJC201, patch 4. |
| Fenêtres | touche reçue, invite de `wheelkeys learn` (patch 3). |
| `mcuinfo`, `usbmode host|device` | version et état du MCU ; rôle du port USB 0 par `/sys/class/dual_role_usb/otg` (host : clé USB, plus d'ADB). |

| Thème (`tools/twrp/jac8227l_theme.py`) | comme `ujc201_theme.py`, mis en page pour `landscape_mdpi` (800 × 480, mis à l'échelle 1024 × 600 par TWRP) : Advanced > tableau de bord véhicule / MCU (page `jac_vehicle` : CPU, ACC / frein / feux, version et horloge du MCU, dernière touche, boutons Apprendre / Table), infos MCU, touches (apprentissage, afficher), USB hôte / PC. Valeurs = propriétés `jac.*` de `jacfix`, lues par `%property.jac.<nom>%` (géré par TWRP 9.0 sans patch du binaire). |
| Langues | textes ajoutés (`jac_*`) traduits dans les 19 langues de TWRP 9.0 (`gui/theme/common/languages`). |
| « System Image » | sauvegarde / restauration brute de `ANDROID` (system), comme l'UJC201. |

Patchs TWRP 9.0 : `tools/twrp/apply_twrp_patches_8227l.py` (appliqué par la CI après `repo sync`), qui reprend les
patchs 2 à 5 de l'UJC201 (copie dans `tools/twrp/ujc201/`), adapte le patch 1 au `data.cpp` de TWRP 9.0 et ajoute le
thème. Essai hors unité : le script passe sur les sources `android-9.0` de TWRP (deux passages, idempotent) ;
`jacfix` testé sous `qemu-arm` avec des trames MCU simulées (11 touches chargées, façade et molette donnent la bonne
action). Démarrage de TWRP vérifié sur l'unité (b7fix) ; touches et thème : build 9.

## Flasher TWRP

- SP Flash Tool, onglet Download, cocher **seulement** `RECOVERY` ;
- ou, depuis le stock en adb root, écrire la partition `RECOVERY` avec `dd` (sauvegarde complète faite avant ;
  protection d'écriture `sw_wp_en` coupée puis remise, piège 17). C'est ce chemin qui a marché sur l'autre AC8227L
  (fastboot n'y était pas disponible).

Entrer dans le recovery : menu du LK (« Select Boot Mode »), ou `adb reboot recovery`.

## Arbres et dépôts existants

- [twrpdtgen/android_device_alps_8227L_demo](https://github.com/twrpdtgen/android_device_alps_8227L_demo) (branche
  `JCAC10003-OC2-V1.0.33B7-210831_1636`) : arbre généré automatiquement depuis un recovery JCAC10003 de 2021. Mêmes
  adresses que nous ; thème portrait, astuce `PLATFORM_SECURITY_PATCH` 2099, jamais compilé ni testé à notre
  connaissance. Copie : [EZ-302/TWRP_DevTreeGen_android_device_alps_8227L_demo](https://github.com/EZ-302/TWRP_DevTreeGen_android_device_alps_8227L_demo).
- XDA, autres autoradios AC8227L : [TWRP Josmile / Xonrich 8227L (Android 10)](https://xdaforums.com/t/root-flash-twrp-josmile-xonrich-mtk-8227l-vw-head-unit-android-10.4132083/),
  [YT9217 / YT9218 (8227L, 1/16 Go)](https://xdaforums.com/t/rom-firmware-brick-recovery-for-7-android-head-unit-ac8227l-yt9217-yt9218-1-16gb.3931863/),
  [recueil de firmwares 8227L](https://xdaforums.com/t/collection-of-8227l-firmware-android-vers-6-9.4003935/).
  Autres cartes : ne pas flasher leurs images sur une JCAC10003.
- Aucun arbre LineageOS public pour le 8227L trouvé.
