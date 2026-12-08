# prebuilt/kernel

Noyau **stock** Jancar du firmware **JCAC10003-OC2-V1.1.21R7-240507_0757**, extrait tel quel du `boot.img` d'une
unité JCAC10003 (sauvegarde eMMC du 08/12/2026) : en-tête MediaTek `KERNEL`, zImage, DTB stock ajouté. Publié avec
l'accord du propriétaire de l'unité.

- `Linux version 3.18.79+ (jac0416@jacxp) (gcc version 6.3.1 20170404 (Linaro GCC 6.3-2017.05) ) #2 SMP PREEMPT Tue May 7 08:28:41 CST 2024`
- SHA-256 de `kernel` : `f1c6ab4251d17f7e6c87e77097edd7cd378b50c912b6c6f97c9ea964be33a243`
- ramdisks acceptés : gzip seulement (`CONFIG_RD_GZIP`).

**Pourquoi ce noyau et pas celui de la V1.1.80R6** (celui de TWRP) : les modules Wi-Fi, Bluetooth, GPS et FM sont
dans la partition vendor (`/vendor/lib/modules`) et le noyau a `CONFIG_MODVERSIONS=y` : ils ne se chargent qu'avec
le noyau du **même firmware** que le vendor. Unité sur un autre firmware : prendre le noyau de son propre
`boot.img`. Le DT final est le même pour les deux noyaux (ODMDTBO de l'unité appliqué : aucun écart).

Le noyau libre LibreHU (`LibreHU/android_kernel_autochips_AC8227L`) le remplacera quand il aura démarré sur une unité.
