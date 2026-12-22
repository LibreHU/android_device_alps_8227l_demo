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
   AC8227L (fils XDA plus bas), ce qui laisse penser que la vérification n'y est pas imposée.
2. **Compteur de démarrages du LK** (MetaZone `0x101A2`) : +1 à chaque démarrage, et au-delà de 4 le LK lance le
   recovery. Le stock le remet à 0 une fois Android démarré. Une ROM qui ne le fait pas finit dans le recovery au
   6ᵉ démarrage : la ROM LibreHU le remet à 0 (`mtz_bootok`, branches `lineage-*`). **Sauf les builds jusqu'au
   17/12/2026 inclus** : l'outil y appelait le pilote avec ses arguments dans un mauvais ordre et ne remettait rien
   à 0 (relevé dans le code le 22/12/2026, corrigé pour le prochain build).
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
9. **`init.rc` du stock modifié par Jancar** : zygote lancé tôt (`class core`), import de
   `/vendor/etc/init/init.jancar.rc` (chargé de toute façon : dossier `/vendor/etc/init`), service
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
    firmware du vendor de l'unité (V1.1.21R7 dans les branches `lineage-*`). TWRP ne charge pas de module : son
    noyau V1.1.80R6 convient, et le DT final est le même (ODMDTBO de l'unité appliqué aux deux DTB : aucun écart).
14. **Firmware stock et sécurité** : le `/init.jancar.rc` du ramdisk stock ouvre adb sur le réseau (port 5555), passe
    SELinux en permissif une fois Android démarré (`setenforce 0`) et met plusieurs périphériques en 0777. La ROM
    LibreHU reprend seulement les droits utiles (UART du MCU, `gpios_ioctl`, contrôle anti-copie Jancar `mfi_encrypt`, rétroéclairage), en 0660.

## Flasher TWRP

- SP Flash Tool, onglet Download, cocher **seulement** `RECOVERY` ;
- ou, depuis le stock en adb root, écrire la partition `RECOVERY` avec `dd` (sauvegarde complète faite avant).

Entrer dans le recovery : menu du LK (« Select Boot Mode »), ou `adb reboot recovery`.

## Fastboot

`adb reboot bootloader` ne mène pas à fastboot : le LK Jancar a retiré le test RTC de MediaTek (« close Check RTC to
know if system want to reboot to Fastboot »). Le preloader stock accepte encore, à chaque démarrage et pendant un
court instant, les mots-clés de l'outil MediaTek sur son port série USB (« MediaTek PreLoader USB VCOM », 0e8d:2000) :
à `FASTBOOT` il répond `TOOBTSAF` et passe le mode 99 au LK, qui démarre fastboot (USB 0bb4:0c01). Rien n'est écrit.

```bash
python3 tools/mtk_fastboot.py
```
Lancer le script, puis redémarrer l'unité (`adb reboot`, ou contact coupé / remis), câble USB sur le port que prend
SP Flash Tool. Ensuite `fastboot devices` (l'écran peut rester noir : le LK Jancar laisse le rétroéclairage à
l'ARM2).

**Pas de `fastboot boot`** (vérifié le 08/12/2026 dans la table des commandes du LK 21R7, `fastboot_init` à
`0x81e25500`) : la commande n'est pas enregistrée, donc `fastboot boot <image>` ne fait rien et l'unité repart en
démarrage normal. Commandes réellement reconnues : `getvar:`, `signature`, `flash:`, `erase:`, `continue`, `reboot`,
`reboot-bootloader`, `download:`, `oem p2u`, `oem reboot-recovery`, `oem unlock`, `oem lock`, `oem key`, `oem lks`,
`flashing unlock`, `flashing lock`, `flashing get_unlock_ability`.

`fastboot flash` est gardé par une permission par partition (`download for partition '%s' is not allowed`,
`failed to get download permission for partition '%s'`) ; sur une unité `unlocked: no` il faut s'attendre à un refus.
Ne pas lancer `fastboot flashing unlock` ni `oem unlock` : la confirmation se fait par **Volume +** sur la matrice du
clavier du SoC (`keypad@10011000`, Vol+ = `0x73`, Vol− = `0x72`), absente de la façade des JCAC10003, et le
déverrouillage efface les données. Pour écrire `RECOVERY`, passer par `dd` depuis Android root ou SP Flash Tool.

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
