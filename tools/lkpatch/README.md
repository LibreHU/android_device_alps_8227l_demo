# lkpatch — LK patché pour les AC8227L Jancar (JCAC10003, JCAC10S08)

*English: [README.en.md](README.en.md)*

Fabrique une copie patchée du LK (chargeur de démarrage) **de votre unité**, à partir de votre sauvegarde. Même outil
dans le navigateur, sans rien installer : [librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html)
(le fichier reste sur votre ordinateur ; mêmes options, mêmes refus, même fichier à l'octet près, et ses « Détails »
affichent les lignes de `lkpatch.py`).

> **Expérimental.** Le LK produit n'a pas encore démarré sur une unité. Vérifié sur trois LK stock (V1.1.21R7 et
> V1.1.80R6 de la JCAC10003, LK de 2020 de la JCAC10S08) : mêmes endroits que le LK patché à la main qui marche sur
> une JCAC10003 (JAC_829C1), et nouveau code exécuté dans un émulateur (unicorn) avec les vraies fonctions du LK. Le preloader n'est jamais touché : SP Flash
> Tool remet toujours le LK d'origine.

## Ce que ça change

| LK d'origine | LK patché |
|---|---|
| `reboot recovery` pose un drapeau RTC que le LK n'efface jamais : recovery à chaque démarrage, même après un reflash | le drapeau sert une fois |
| commande `boot-recovery` restée dans `MISC` : même boucle | la commande sert une fois (les arguments du recovery restent) |
| compteur MetaZone `0x101A2` : recovery forcé après 5 démarrages non confirmés par l'Android de Jancar | compteur coupé (les LK plus anciens, comme celui de la JCAC10S08, n'en ont pas) |
| `reboot bootloader` (drapeau RTC fastboot) ignoré | ouvre fastboot, une fois ; `bootonce-bootloader` dans `MISC` aussi |
| `fastboot flashing unlock` / `lock` : touche Volume (absente) puis effacement de `userdata` | sans touche, données gardées |
| déverrouillé : écran « Orange State » de 5 s | sauté (`--keep-orange` le garde) |

## Utilisation

```
python3 lkpatch.py emmc_user.bin
```

Entrée : la sauvegarde complète de l'eMMC (commence à `0x0`, avec la table GPT : `emmc_user.bin` du tuto 5), ou une
image LK (`lk.bin`, `lk.img`). Sortie : `lk-librehu.bin`, et `lk-stock.bin` (copie de votre LK d'origine) quand
l'entrée est une sauvegarde. Options : `--keep-orange` garde l'écran « Orange State », `--check` vérifie sans rien
écrire, `-o nom.bin` change le nom du fichier produit (refusé s'il remplacerait l'entrée ou `lk-stock.bin`). Un `lk-stock.bin` déjà dans le dossier est gardé s'il est identique au LK de la sauvegarde ; sinon (autre unité, autre sauvegarde) rien n'est écrit. Python 3,
aucune dépendance.

Écrire : SP Flash Tool, onglet **Download**, scatter de [`scatter/`](../../scatter/README.md), tout décocher sauf
**LK**, *Location* = `lk-librehu.bin`, Download, brancher l'unité éteinte. Retour : la même chose avec `lk-stock.bin`.
**Jamais Format All ni Firmware Upgrade.**

## Comment ça marche

- Chaque firmware a son LK : rien n'est à un offset fixe. Chaque endroit est trouvé par la forme du code (référence à
  une chaîne, suite d'instructions, structure de la fonction), les adresses sont recalculées pour le fichier ; si un
  endroit manque ou est trouvé deux fois, rien n'est écrit. Un LK déjà patché est refusé.
- Le code ajouté ([`cave.S`](cave.S), Thumb-2, indépendant de la position) va dans la fin inutilisée de la table des
  noms de partitions de fastboot (128 entrées de `0x50` octets, ~29 utilisées, la recherche s'arrête au premier nom
  vide). Ses adresses (strcmp, recherche de partition, écriture eMMC, fonctions RTC, variable du mode de démarrage)
  sont dans une table remplie par `lkpatch.py`.
- Reconstruire `CAVE` après une modification de `cave.S` :
  `arm-none-eabi-as -mthumb -mcpu=cortex-a7 -o cave.o cave.S && arm-none-eabi-ld -Ttext=0 -e bcb_entry -o cave.elf cave.o && arm-none-eabi-objcopy -O binary cave.elf cave.bin`
  puis reporter `cave.bin` (hexadécimal) et les adresses de `arm-none-eabi-nm -n cave.elf` dans `lkpatch.py` et dans
  `assets/lkpatch.js` du site (les deux doivent donner le même fichier).
- Contexte (modes de démarrage, drapeaux RTC, compteur, verrou) : `docs/LK.md` du
  [dépôt noyau AC8227L](https://github.com/LibreHU/android_kernel_autochips_ac8227l/blob/main/docs/LK.md).

| LK stock (SHA-256 de l'image) | Firmware | Résultat |
|---|---|---|
| `24db8e07b8963986…` | V1.1.21R7 | 10 modifications trouvées ; mêmes endroits que le LK patché à la main essayé |
| `6cdeba6360693cfa…` (`lk.img`), `aa19c9e66a743605…` (partition) | V1.1.80R6 | 10 modifications trouvées |
| `e1b4300bf101b1e6…` (partition) | JCAC10S08 « CMLPLAY 9010A », LK de 2020 | 9 modifications trouvées : pas de compteur MetaZone dans ce LK ; code ajouté exécuté dans l'émulateur avec ses fonctions |
