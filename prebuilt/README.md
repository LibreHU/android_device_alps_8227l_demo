# prebuilt/kernel

Noyau **stock** Jancar du firmware **JCAC10003-OC2-V1.1.21R7-240507_0757**, extrait tel quel du `boot.img` (et du
`recovery.img` : même noyau) de l'unité JCAC10003 du propriétaire du projet (sauvegarde eMMC du 08/12/2026) :
en-tête MediaTek `KERNEL`, zImage, DTB stock ajouté. Le même fichier que dans les branches `lineage-*`. Publié avec
l'accord du propriétaire de l'unité.

- `Linux version 3.18.79+ (jac0416@jacxp) (gcc version 6.3.1 20170404 (Linaro GCC 6.3-2017.05) ) #2 SMP PREEMPT Tue May 7 08:28:41 CST 2024`
- SHA-256 de `kernel` : `f1c6ab4251d17f7e6c87e77097edd7cd378b50c912b6c6f97c9ea964be33a243`

Jusqu'au 08/12/2026, TWRP prenait le noyau de la V1.1.80R6 (18/11/2025, SHA-256
`14bb2619fe4db40ad423661ff17a4358861dd1e6ecd3e31de31899878b418f48`) : même config et même DTB, mais jamais démarré
sur l'unité, alors que le noyau V1.1.21R7 est celui qu'elle fait tourner. Il est aussi 236 Kio plus petit.
- ramdisks acceptés : gzip seulement (`CONFIG_RD_GZIP`).

Le noyau libre LibreHU (`LibreHU/android_kernel_autochips_AC8227L`) le remplacera quand il aura démarré sur une unité.
