# TWRP — Jancar JCAC10003 (Autochips AC8227L)

Arbre de recovery TWRP pour l'autoradio Jancar **JCAC10003** (carte JAC_829C1, SoC Autochips **AC8227L** de la
famille MediaTek MT8127, 4 × Cortex-A7, GPU Mali-450, écran LVDS 1024 × 600). Nom stock : `8227L_demo`.
[English](README.en.md)

Autre carte : **JAC_8229C2** (écran MIPI DSI 720 × 1280 monté en paysage, firmware V1.1.80R6). Depuis la build 16
(`1db2a89`), TWRP tourne l'affichage (`librehu_rotation`) et le tactile (`touchrot`) sur un écran portrait monté en
paysage : **pas encore essayé** sur cette carte ([docs/RECOVERY.md](docs/RECOVERY.md)).

| Élément | Valeur |
|---|---|
| Manifeste | `minimal-manifest-twrp/platform_manifest_twrp_omni`, branche `twrp-9.0` |
| Noyau | **stock** V1.1.21R7 (3.18.79, 07/05/2024), celui de l'unité, `prebuilt/kernel` ([détail](prebuilt/README.md)) |
| Partitions | `recovery.fstab` (tirée du `recovery.fstab` et du scatter stock) |
| Thème | `landscape_mdpi` (1024 × 600), français par défaut |

## Construire
CI : `.github/workflows/build-twrp.yml` (onglet Actions, « Run workflow »). La compilation tourne dans un conteneur
Ubuntu 18.04 (outils de twrp-9.0) ; l'image est vérifiée (taille ≤ 16 Mio, adresses du `boot.img` stock) puis
publiée en prerelease `twrp-8227l-build-<n>`.

## État (unité JCAC10003, 22/12/2026)
**Démarre et fonctionne** depuis la build 7 corrigée (`nonplat_*contexts` pour l'init stock 8.1,
[docs/RECOVERY.md](docs/RECOVERY.md), piège 18). Dernière build : **16** (`1db2a89`, 16/12), utilisée sur l'unité le
17/12 pour installer un zip. Corrigés après essai sur l'unité : température CPU absente (build 10), luminosité inversée
(build 11). « À vérifier » = dans la build 16, sans retour d'essai. Les fonctions sont celles du TWRP UJC201 / AC8257
([android_device_alps_ac8257_demo](https://github.com/LibreHU/android_device_alps_ac8257_demo/tree/twrp)), adaptées.

| Fonction | État |
|---|---|
| Démarrage depuis `RECOVERY` (noyau stock, init stock) | OK |
| Affichage 1024 × 600, tactile (calibration usine `pointercal.xml`) | OK |
| MCU Jancar (`/dev/ttyMT1`, `/sbin/jacfix`) : version, horloge, ACC | OK (version `JCMM30-0-2024.06.09_23:12` lue) |
| Barre d'état : température CPU à gauche, ACC / frein / feux à droite | à vérifier (build 16) |
| Touches de façade + molette (table apprise par Jancar, `/etc/jac8227l_keys.conf`) | à vérifier (build 16) |
| Touches au volant | à apprendre : Advanced > Touches : apprentissage |
| Navigation aux touches (cadre sur l'élément actif) | à vérifier (build 16) |
| Advanced : tableau de bord véhicule / MCU, infos MCU, touches, USB hôte / PC | à vérifier (build 16) |
| Textes en 19 langues (toutes celles de TWRP 9.0) | à vérifier (build 16) |
| Sauvegarde / restauration, « System Image » | à vérifier |

Pas repris de l'UJC201 : « Power info » (aucune sonde de tension d'entrée connue sur cette carte), zips boot 32 Mio
(`BOOTIMG` = 16 Mio, l'image tient), BCB sur `para` (le LK de l'AC8227L lit `MISC`).

### Touches de façade et molette
Le MCU envoie chaque touche en trame `0x20` `[canal, valeur…]` ; `jacfix` la compare à la table et l'envoie à TWRP.
Table par défaut = celle que Jancar a apprise sur la JCAC10003 (`/jancar/config/ivi-studykey.ini`), décodée comme le
fait le service Jancar `ivi-services`.

| Touche | Valeur MCU (canal 3, octet 1) | Dans TWRP |
|---|---|---|
| POWER (appui court) | 0..2 | OK (appui) |
| NEXT / PREV | 21..25 / 101..105 | élément du dessous / du dessus |
| PLAY / PAUSE | 228..232 | OK (appui) |
| MUTE, MODE | 79..83, 126..130 | retour |
| RADIO, EQ | 194..198, 174..178 | menu principal |
| Rétroéclairage | 151..155 | écran éteint / allumé |
| Molette (canal 2) | octet 2 = 0 (sens +) / 1 (sens −) | élément suivant / précédent, un cran = un pas |

Autre table : Advanced > Touches : apprentissage (`wheelkeys learn`), ou un fichier
`/data/media/0/TWRP/jac8227l_keys.conf` (prioritaire). Essai sans reflasher : `adb push jac8227l_keys.conf /tmp/`
(relu par `jacfix` en ~1 s).

Couper les touches au volant : Advanced > Touches : volant activé / désactivé (`wheelkeys toggle`, ou
`wheelkeys off` / `wheelkeys on`). Seuls les canaux du volant (5, 6) et du boîtier CAN (7) sont coupés : façade,
molette et télécommande restent actives. Revenir à la table par défaut : Advanced > Touches : revenir à la table par
défaut (`wheelkeys reset`, supprime la table apprise).

## Avant de flasher
- Sauvegarder toute l'eMMC (SP Flash Tool, onglet **Readback** uniquement) : liste prête dans
  [`scatter/`](scatter/README.md).
- Image sans signature Jancar : le LK peut la refuser si sa politique vérifie le recovery (écran rouge). Le démarrage
  normal n'est pas touché. « green » ne dit pas si le LK vérifie. Une TWRP non signée a démarré depuis `RECOVERY` sur
  une autre AC8227L (pas une Jancar).
- Démarrage avec l'`/init` du recovery stock V1.1.21R7 (l'init de TWRP bloque au coldboot avec le noyau stock) :
  [docs/RECOVERY.md](docs/RECOVERY.md), piège 16.
- Flash : SP Flash Tool, onglet Download, cocher **seulement** `RECOVERY`. Jamais Format All ni Firmware Upgrade.
- Compteur de démarrage du LK (metazone `0x101A2`) : remis à 0 par Android stock ; au-delà de 4 démarrages ratés, le
  LK lance la recovery.

## À vérifier sur l'unité
Couleurs (`TARGET_RECOVERY_PIXEL_FORMAT` non fixé), tactile GT928, luminosité, USB (adb / MTP), carte SD, clé USB.
