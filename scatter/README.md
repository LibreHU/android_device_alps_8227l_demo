# SP Flash Tool — JCAC10003 (AC8227L, 2 Go / 64 Go)

*English: [README.en.md](README.en.md)*

| Fichier | Rôle |
|---|---|
| `AC8227L_JCAC10003_64GB_Android_scatter.txt` | scatter stock V1.1.80R6 dont seule la taille de `userdata` change : celle d'une eMMC de 64 Go (0xE90000000 octets), d'après la table GPT lue sur une unité 2 Go / 64 Go (08/12/2026). Depuis le 16/12/2026 : `preloader` et `pgpt` ne sont plus inscriptibles (`is_download: false`), `pgpt` et `sgpt` restent dans le scatter sans être sélectionnables et la ligne `skip_pmt_operate` est retirée, soit la structure du scatter stock de la JCAC10S08 (fait avec WwR MTK, comme ceux de 4PDA). Essais avec SP Flash Tool v5.2404 : `skip_pmt_operate: true` exige `pgpt` coché (« Please pgpt partition MUST be selected… ») ; sans entrées `pgpt` / `sgpt`, il répond « PMT changed for the ROM » (rien n'est écrit). Ne jamais suivre son conseil « Format All + Download ». Si ce message revient : Write Memory, `EMMC_USER`, adresse de début de la partition (LK : `0x1CA0000`). |
| `readback_ui_bak.xml` | liste de l'onglet **Readback** de SP Flash Tool v5 : les 28 zones de l'eMMC (preloader, GPT primaire, 25 partitions, GPT secondaire), une par fichier. `userdata` (55,4 Gio, données personnelles) est décochée. |

> **Unités essayées** : ce scatter, le noyau LibreHU 8227L, son menu de démarrage et TWRP 8227L sont essayés sur la
> **JCAC10003 carte JAC_829C1** (firmware V1.1.21R7, écran 1024 × 600). Sur la carte **JAC_8229C2** (écran MIPI
> 720 × 1280, firmware V1.1.80R6), seul le noyau LibreHU r78 ou plus récent est essayé, avec le menu de démarrage, dans
> une image boot faite avec les fichiers de démarrage V1.1.80R6 **de l'unité** : démarre, écran OK (16/12/2026).
> Depuis r80 (17/12/2026), l'image boot des releases du noyau choisit seule les fichiers V1.1.21R7 ou V1.1.80R6 :
> pas encore essayée sur une carte. TWRP 8227L
> n'y est pas encore essayée. Une JAC_8229C2 a redémarré en boucle le 16/12/2026 après le flash d'anciennes images
> (noyau avec menu et TWRP), et n'est revenue qu'avec sa sauvegarde complète. Autres cartes : rien d'essayé.
> **Faites toujours la sauvegarde ci-dessous avant d'écrire quoi que ce soit.**

## Sauvegarde (Readback)

1. Charger le scatter `AC8227L_JCAC10003_64GB_Android_scatter.txt` dans SP Flash Tool (onglet Download). Le fichier
   `preloader.bin` de **votre** unité (ou du firmware stock de votre modèle) doit être dans le même dossier : SP Flash
   Tool y lit les réglages de la mémoire vive. Il n'est pas fourni ici. Ce scatter ne peut pas l'écrire
   (`is_download: false`). Si SP Flash Tool refuse alors de travailler (erreur `S_DL_GET_DRAM_SETTINGS_FAIL`,
   5054), remettre `is_download: true` sur la seule ligne `preloader` et **décocher** la case `preloader` dans Download.
2. Onglet **Readback** : **Add** trois lignes, puis double-cliquer chacune pour régler fichier, région, début et
   longueur. C'est toute l'eMMC sauf `userdata` (vos données personnelles, 55 Gio), 2,9 Gio en tout :

   | Fichier | Région | Début | Longueur | Contenu |
   |---|---|---|---|---|
   | `preloader_backup.bin` | `EMMC_BOOT_1` | `0x0` | `0x40000` | preloader |
   | `emmc_user_no_userdata.bin` | `EMMC_USER` | `0x0` | `0xB6300000` | GPT primaire jusqu'à `cache` (toutes les partitions sauf `userdata`) |
   | `sgpt.bin` | `EMMC_USER` | `0xE8FF80000` | `0x80000` | GPT secondaire (fin du disque) |

3. Cliquer **Read Back**, puis brancher l'autoradio éteint (USB).

SP Flash Tool V5.2404 ignore la liste `readback_ui_bak.xml` pour MT8127 (onglet Readback vide, vu le 08/12/2026) :
les trois lignes ci-dessus, ajoutées à la main, sont ce qui a marché. Le XML reste ici pour d'autres versions : le
copier à côté de `flash_tool.exe`, SP Flash Tool fermé ; ses 28 lignes (un fichier par partition) demandent alors
chacune un dossier.

Autre taille d'eMMC (16 ou 32 Go) : seule la ligne `sgpt` change : début = nombre de secteurs × 512 − `0x80000`
(`cat /sys/block/mmcblk0/size`, ou la table GPT de l'unité).

Les 28 zones du XML (2 916 Mio en tout) suivent la table GPT de l'unité, sans trou ni recouvrement :

| Fichier | Partition | Début | Longueur |
|---|---|---|---|
| `preloader_backup.bin` | preloader (EMMC_BOOT_1) | 0x0 | 0x40000 |
| `pgpt.bin` | GPT primaire | 0x0 | 0x80000 |
| `proinfo.bin` | PRO_INFO | 0x80000 | 0x300000 |
| `nvram.bin` | NVRAM | 0x380000 | 0x500000 |
| `protect_f.bin` | PROTECT_F | 0x880000 | 0xa00000 |
| `protect_s.bin` | PROTECT_S | 0x1280000 | 0xa00000 |
| `seccfg.bin` | SECCFG | 0x1c80000 | 0x20000 |
| `lk.bin` | LK | 0x1ca0000 | 0x60000 |
| `tee1.bin`, `tee2.bin` | TEE1, TEE2 | 0x1d00000, 0x2200000 | 0x500000 |
| `arm2.bin` | ARM2 | 0x2700000 | 0x400000 |
| `boot.img` | BOOTIMG | 0x2b00000 | 0x1000000 |
| `recovery.img` | RECOVERY | 0x3b00000 | 0x1000000 |
| `secro.img` | SEC_RO | 0x4b00000 | 0x600000 |
| `misc.bin` | MISC | 0x5100000 | 0x80000 |
| `logo.bin` | LOGO | 0x5180000 | 0x300000 |
| `metazone.bin` | METAZONE | 0x5480000 | 0x100000 |
| `odmdtbo.img` | ODMDTBO | 0x5580000 | 0x80000 |
| `vendor.img` | VENDOR | 0x5600000 | 0x20000000 |
| `expdb.bin` | EXPDB | 0x25600000 | 0xa00000 |
| `kb.bin`, `dkb.bin`, `frp.bin` | KB, DKB, FRP | 0x26000000, 0x26100000, 0x26200000 | 0x100000 |
| `jancar.bin` | jancar | 0x26300000 | 0x20000000 |
| `system.img` | ANDROID | 0x46300000 | 0x60000000 |
| `cache.img` | CACHE | 0xa6300000 | 0x10000000 |
| `userdata_NOT_BACKED_UP.img` (décochée) | userdata | 0xb6300000 | 0xdd9c80000 |
| `sgpt.bin` | GPT secondaire | 0xe8ff80000 | 0x80000 |

**Gardez la sauvegarde pour vous** : les zones `PRO_INFO`, `NVRAM`, `PROTECT_F`, `PROTECT_S` (dans
`emmc_user_no_userdata.bin`, ou leurs fichiers du XML) contiennent le numéro de série, les adresses MAC et la
calibration de **votre** unité. Ne les publiez pas et ne les écrivez pas sur
une autre unité.

## Écriture (Download)

Ne cocher qu'une partition (ex. `RECOVERY` pour TWRP). **Jamais Format All ni Firmware Upgrade** : ils effacent
`NVRAM`, `PRO_INFO`, la calibration et la table GPT.

## Restaurer la sauvegarde (Write Memory)

Remet l'eMMC dans l'état de la sauvegarde (toutes les partitions sauf `userdata`, qui n'est pas touchée). Méthode
qui a ramené l'unité en boucle du 16/12/2026.

1. Couper toute l'alimentation de l'autoradio (+12 V permanent compris) quelques minutes : efface le drapeau
   « recovery » que la commande `reboot recovery` laisse dans l'horloge (RTC) et que le LK stock ne remet jamais à zéro.
2. SP Flash Tool, scatter chargé, **Ctrl+Alt+V** (titre « Advanced Mode »), menu **Window › Write Memory**.
3. File Path = `emmc_user_no_userdata.bin` de **cette** unité ; Region = `EMMC_USER` ; **Begin Address = `0x0`**
   (le champ peut être prérempli avec une autre valeur, par exemple `0x1F600000` : la sauvegarde serait alors écrite
   décalée, par-dessus les partitions) ; `by DRAM`.
4. **Write Memory**, puis brancher l'autoradio éteint. Attendre « OK » (3 Go, quelques minutes).
5. Le preloader seulement s'il a été écrit par erreur : même chose avec `preloader_backup.bin`, Region = `EMMC_BOOT_1`,
   Begin Address = `0x0`. Si l'outil se connecte par « MediaTek PreLoader USB VCOM », le preloader démarre : ne pas l'écrire.

L'onglet **Firmware Upgrade** de SP Flash Tool v5 (« FW file », options UFS) ne restaure pas une sauvegarde :
ne jamais lui donner ce fichier.
