# Scatter SP Flash Tool — JCAC10003

`AC8227L_JCAC10003_64GB_Android_scatter.txt` : scatter stock V1.1.80R6, `userdata` et `sgpt` à la taille d'une eMMC
de 64 Go (0xE90000000 octets), d'après la table GPT lue sur une unité 2 Go / 64 Go (08/12/2026). Les 25 partitions
ont les mêmes adresses que le scatter stock.

Usage : **Readback** pour sauvegarder ; **Download** en ne cochant qu'une partition (ex. `RECOVERY`).
Jamais **Format All** ni **Firmware Upgrade** (effacent `NVRAM`, `PRO_INFO`, la calibration et la table GPT).
