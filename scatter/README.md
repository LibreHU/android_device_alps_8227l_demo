# SP Flash Tool — JCAC10003 (AC8227L, 2 Go / 64 Go)

*English: [README.en.md](README.en.md)*

| Fichier | Rôle |
|---|---|
| `AC8227L_JCAC10003_64GB_Android_scatter.txt` | scatter stock V1.1.80R6 dont seule la taille de `userdata` change : celle d'une eMMC de 64 Go (0xE90000000 octets), d'après la table GPT lue sur une unité 2 Go / 64 Go (08/12/2026). `sgpt` garde l'adresse `0xffff0000` du stock (SP Flash Tool la place lui-même à la fin de l'eMMC). |
| `readback_ui_bak.xml` | liste de l'onglet **Readback** de SP Flash Tool v5 : les 28 zones de l'eMMC (preloader, GPT primaire, 25 partitions, GPT secondaire), une par fichier. `userdata` (55,4 Gio, données personnelles) est décochée. |

## Sauvegarde (Readback)

1. Fermer SP Flash Tool.
2. Copier `readback_ui_bak.xml` dans le dossier de SP Flash Tool (à côté de `flash_tool.exe`), en remplaçant
   l'ancien.
3. Relancer SP Flash Tool, charger le scatter `AC8227L_JCAC10003_64GB_Android_scatter.txt` (onglet Download). Le
   fichier `preloader.bin` de **votre** unité (ou du firmware stock de votre modèle) doit être dans le même dossier :
   SP Flash Tool y lit les réglages de la mémoire vive. Il n'est pas fourni ici. Ne jamais l'écrire (case `preloader`
   décochée dans Download).
4. Onglet **Readback** : les 28 lignes apparaissent. Elles ne donnent qu'un nom de fichier, sans dossier : choisir le
   dossier de sauvegarde en double-cliquant chaque ligne, puis cliquer **Read Back** et brancher l'autoradio éteint
   (USB).

Les fichiers font 2 916 Mio en tout. Les zones suivent la table GPT de l'unité, sans trou ni recouvrement :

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

**Gardez la sauvegarde pour vous** : `proinfo.bin`, `nvram.bin`, `protect_f.bin`, `protect_s.bin` contiennent le
numéro de série, les adresses MAC et la calibration de **votre** unité. Ne les publiez pas et ne les écrivez pas sur
une autre unité.

Autre taille d'eMMC (16 ou 32 Go) : seules les lignes `userdata` et `sgpt` changent ; les reprendre de la table GPT
de l'unité (`/proc/partitions` ou `sgdisk -p`).

## Écriture (Download)

Ne cocher qu'une partition (ex. `RECOVERY` pour TWRP). **Jamais Format All ni Firmware Upgrade** : ils effacent
`NVRAM`, `PRO_INFO`, la calibration et la table GPT.
