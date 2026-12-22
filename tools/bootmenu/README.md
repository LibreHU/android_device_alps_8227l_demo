# Menu de démarrage AC8227L (JCAC10003)

*Dérivé du menu UJC201 / AC8257 (`android_device_alps_ac8257_demo`, branche `twrp`, `tools/bootmenu`).*

**Version à jour du menu** (plein écran en 1280 × 720 et 1280 × 800, racine 21R7 ou 80R6 choisie toute seule) :
[`tools/ac8227l/bootmenu` du noyau](https://github.com/LibreHU/android_kernel_autochips_AC8227L/tree/main/tools/ac8227l/bootmenu),
celle des ROM. Celle d'ici (1024 × 600) reste dans TWRP (`/sbin/bootmenu`) jusqu'à la prochaine build.

`bootmenu` remplace `/init` dans le ramdisk du `boot.img` stock (le vrai `init` est gardé en `/init.stock`).
Au démarrage : TWRP / Android / Fastboot sur l'écran 1024 × 600, Android tout seul au bout de 3 s ; un toucher met
en pause, un toucher sur une carte choisit (sans action : Android au bout d'une minute).

| Choix | Effet |
|---|---|
| TWRP | `boot-recovery` écrit dans `MISC`, puis redémarrage : le LK démarre la partition `RECOVERY` (ce qu'elle contient : TWRP, recovery stock ou `recovery_test` du noyau LibreHU) |
| Android | `/init.stock` reprend le nom `/init` puis démarre : init, ueventd, watchdogd et SELinux comme le stock |
| Fastboot | `bootonce-bootloader` écrit dans `MISC`, puis redémarrage : fastboot du LK **modifié** seulement ([docs/LK.md du noyau](https://github.com/LibreHU/android_kernel_autochips_AC8227L/blob/main/docs/LK.md)) ; un LK stock l'ignore et redémarre Android |

Pourquoi `MISC` et pas `reboot recovery` / `reboot bootloader` : avec ces commandes, le noyau stock pose un drapeau
dans la RTC (`arch_reset`). Le LK V1.1.21R7 ignore celui de fastboot (« close Check RTC ») et ne remet jamais à zéro
celui de recovery : l'unité démarrerait le recovery à chaque fois. Le LK lit `MISC` à chaque démarrage (après le
drapeau RTC et le compteur MetaZone `0x101A2`).

Commande restée dans `MISC` : le LK modifié n'efface pas `bootonce-bootloader`, donc `fastboot reboot` revient en
fastboot. Sortir par `fastboot continue` (démarre `BOOTIMG` sans redémarrer : le menu efface la commande avant de
lancer Android) ou `fastboot flash MISC misc-zero.img` puis `fastboot reboot` (`fastboot erase MISC` ne fait rien sur
ce LK). Le menu efface aussi un `boot-recovery` resté (cas où `BOOTIMG` démarre quand même).

Sans écran (fb0 absent ou format inconnu) : Android directement. Cartes empilées : seule la coordonnée Y du
tactile compte, un axe X inversé (dalles dont `pointercal.xml` inverse X) ne change rien.

## Construire

```bash
sh tools/bootmenu/build.sh
```
```bash
python3 tools/bootmenu/mkboot.py prebuilt/boot_stock_v1.1.21r7.img boot_bootmenu.img
```

`build.sh` : clang + lld, ARM32 Cortex-A7, statique, sans libc (appels système directs) ; `gen_ui.py` (Pillow,
polices Roboto sous licence Apache 2.0 dans `fonts/`) génère `ui_data.h` et l'aperçu `preview/bootmenu.png`.
La CI `.github/workflows/bootmenu.yml` publie l'image stock et l'image avec le menu.

## Avant de flasher

- L'image stock finit par 256 octets de signature (démarrage vérifié du LK MediaTek). L'image avec le menu ne l'a
  pas : un LK verrouillé qui exige la vérification la refusera. Retour : reflasher `boot_stock_v1.1.21r7.img`.
- Essai sans risque d'abord, dans TWRP (le binaire y est, `/sbin/bootmenu`) : `adb shell /sbin/bootmenu --test`
  (affiche le menu ; Android = quitter).
- `prebuilt/boot_stock_v1.1.21r7.img` : `boot.img` de l'unité JCAC10003 du propriétaire du projet (sauvegarde
  eMMC du 08/12/2026), coupé après sa signature (la partition contient ensuite des restes d'une image plus ancienne),
  publié avec son accord. SHA-256 `353798177f0d463588390d99c68aed9b4aaa7e6e4e18addbdc633acb36c1669f`.
