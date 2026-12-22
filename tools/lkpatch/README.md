# lkpatch — LK patché pour les autoradios Jancar : AC8227L (JCAC10003, JCAC10S08) et AC8257 (UJC201)

*English: [README.en.md](README.en.md)*

Fabrique une copie patchée du LK (chargeur de démarrage) **de votre unité**, à partir de votre sauvegarde. Même outil
dans le navigateur, sans rien installer : [librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html)
(le fichier reste sur votre ordinateur ; mêmes options, mêmes refus, même fichier à l'octet près, et ses « Détails »
affichent les lignes de `lkpatch.py`).

> **Expérimental.** Le LK produit démarre sur une unité JCAC10003 (JAC_8229C2, V1.1.80R6), avec les options par
> défaut. Pas encore essayés sur une unité : les LK V1.1.21R7 et JCAC10S08 produits par ce script, tout LK UJC201, et
> `--logo-wait`. Ceux-là sont vérifiés sur leur LK stock, et le code ajouté est exécuté dans un émulateur (unicorn)
> avec les vraies fonctions du LK. Le preloader n'est jamais touché : SP Flash Tool remet toujours le LK d'origine.

## Ce que ça change (AC8227L)

| LK d'origine | LK patché |
|---|---|
| `reboot recovery` pose un drapeau RTC que le LK n'efface jamais : recovery à chaque démarrage, même après un reflash | le drapeau sert une fois |
| commande `boot-recovery` restée dans `MISC` : même boucle | la commande sert une fois (les arguments du recovery restent) |
| compteur MetaZone `0x101A2` : recovery forcé après 5 démarrages non confirmés par l'Android de Jancar | compteur coupé (`--keep-counter` le garde ; les LK plus anciens, comme celui de la JCAC10S08, n'en ont pas) |
| `reboot bootloader` (drapeau RTC fastboot) ignoré | ouvre fastboot, une fois ; `bootonce-bootloader` dans `MISC` aussi |
| `fastboot flashing unlock` / `lock` : touche Volume (absente) puis effacement de `userdata` | sans touche, données gardées |
| déverrouillé : écran « Orange State » de 5 s | sauté (`--keep-orange` le garde) |

## UJC201 (AC8257)

Son LK est déjà déverrouillé, efface déjà lui-même les demandes `reboot bootloader` et `reboot recovery`, et n'a pas
d'écran « Orange State ». Le patch change donc peu de choses : quelques instructions sur place, aucun code ajouté.

| LK d'origine | LK patché |
|---|---|
| compteur MetaZone `0x101A2` : au-delà de 4 démarrages non confirmés par l'Android de Jancar, le LK cherche `jac.upd` sur la carte SD puis sur la clé USB, et l'installe s'il le trouve | compteur ignoré (`--keep-counter` le garde) |
| `fastboot flashing unlock` / `lock` : touche Volume puis effacement de `userdata` | sans touche, données gardées |

- Sous LineageOS, rien ne remet ce compteur à zéro : un démarrage sur six est plus lent, et une clé qui contient
  `jac.upd` remettrait toute seule le système de Jancar.
- Sous l'Android de Jancar, cette recherche est un secours : ne pas patcher, ou utiliser `--keep-counter`. Une mise à
  jour demandée par Android (index `0x101F2`) marche toujours.
- **Risque.** La partition contient aussi un certificat avec l'empreinte du LK d'origine. Une unité dont le secure
  boot est actif refuserait le LK patché et ne démarrerait pas : c'est le preloader qui en décide (jamais, seulement
  si l'unité est verrouillée, ou toujours ; [wiki de kaeru](https://github.com/R0rt1z2/kaeru/wiki/Can-I-use-kaeru-on-my-device%3F)),
  et le LK patché n'a pas encore été essayé. Bon signe : le journal de démarrage d'une UJC201 dit secure boot éteint
  (`hw sbc: 0`), unité déverrouillée (`lock_state = 0x3`), et ne montre aucun contrôle du LK. À vérifier sur la vôtre
  avant d'écrire : `adb root`, puis `adb shell cat /proc/pl_lk`. Avec `hw sbc: 1`, ne pas écrire le LK patché. Écrire **LK seulement**, laisser `lk2` tel quel, et
  garder SP Flash Tool et le LK d'origine sous la main.

## Utilisation

```
python3 lkpatch.py emmc_user.bin
```

Entrée : la sauvegarde complète de l'eMMC (commence à `0x0`, avec la table GPT : `emmc_user.bin` du tuto 5), ou une
image LK (`lk.bin`, `lk.img`). Sortie : `lk-librehu.bin`, et `lk-stock.bin` (copie de votre LK d'origine) quand
l'entrée est une sauvegarde. Python 3, aucune dépendance.

| Option | Effet |
|---|---|
| `-o nom.bin` | nom du fichier produit ; refusé s'il remplacerait l'entrée (même par un lien) ou `lk-stock.bin` |
| `--check` | vérifie que chaque endroit est trouvé, n'écrit rien |
| `--keep-counter` | garde le compteur de démarrages (utile seulement avec l'Android de Jancar, qui le remet à zéro) |
| `--keep-orange` | AC8227L : garde l'écran « Orange State » |
| `--logo-wait` | AC8227L, essai : attend le logo de démarrage et note le résultat (voir plus bas) |

Un `lk-stock.bin` déjà dans le dossier est gardé s'il est identique au LK de la sauvegarde ; sinon (autre unité, autre
sauvegarde) rien n'est écrit.

Écrire : SP Flash Tool, onglet **Download**, scatter de votre autoradio (JCAC10003 : [`scatter/`](../../scatter/README.md)), tout décocher sauf
**LK**, *Location* = `lk-librehu.bin`, Download, brancher l'unité éteinte. Retour : la même chose avec `lk-stock.bin`.
**Jamais Format All ni Firmware Upgrade.**

## Écran allumé mais noir, sans logo (AC8227L, `--logo-wait`)

Sur l'AC8227L, le LK ne montre pas le logo lui-même : il le charge en mémoire, lève un drapeau pour l'ARM2 (le petit
processeur qui gère l'affichage au démarrage) et continue sans attendre sa réponse. Le noyau efface ensuite l'image
vers 3 s. Si l'ARM2 est en retard, on ne voit rien.

`--logo-wait` attend cette réponse, 2 s au plus et 0 ms si elle est déjà là, puis l'écrit à la fin de `/proc/cmdline` :

`librehu.logo=<réponse>,<attente en ms>,<GPIO43>,<couches allumées>,<adresse de la couche 0>`

| Valeur | Sens |
|---|---|
| réponse `29a` | l'ARM2 a allumé l'affichage |
| réponse `1415f` | l'ARM2 n'a pas répondu en 2 s |
| GPIO43 = `0` | marche arrière détectée : l'ARM2 affiche la caméra au lieu du logo |

La cause exacte n'est pas prouvée : cette option corrige le cas « ARM2 en retard » et sert à mesurer les autres.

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
- Le code de `--logo-wait` ([`logo.S`](logo.S)) est placé après celui de `cave.S` et se reconstruit de la même façon
  (`-e logo_entry`), à reporter dans `LOGO`. Les deux sources redonnent les octets du script (`cave.bin` finit par un `nop` d'alignement, non repris).
- AC8257 : adresse de chargement `0x48000000` au lieu de `0x81E00000` ; le processeur est reconnu par une chaîne du LK.
- Contexte (modes de démarrage, drapeaux RTC, compteur, verrou) : `docs/LK.md` du
  [dépôt noyau AC8227L](https://github.com/LibreHU/android_kernel_autochips_ac8227l/blob/main/docs/LK.md).

| LK stock (SHA-256 de l'image) | Firmware | Résultat |
|---|---|---|
| `24db8e07b8963986…` | V1.1.21R7 | 10 modifications trouvées ; mêmes endroits que le LK patché à la main essayé |
| `6cdeba6360693cfa…` (`lk.img`), `aa19c9e66a743605…` (partition) | V1.1.80R6 | 10 modifications trouvées |
| `e1b4300bf101b1e6…` (partition) | JCAC10S08 « CMLPLAY 9010A », LK de 2020 | 9 modifications trouvées : pas de compteur MetaZone dans ce LK ; code ajouté exécuté dans l'émulateur avec ses fonctions |
| `d3396a2d8db1fd07…` (partition) | UJC201, LK du 22/01/2026 | 5 modifications trouvées ; saut du compteur vérifié dans l'émulateur pour les valeurs 0 à 9 |
| `17f54802396fa487…` (partition) | UJC201, LK du 12/03/2024 | 5 modifications trouvées ; même vérification |
