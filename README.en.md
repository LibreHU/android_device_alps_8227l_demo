# TWRP — Jancar JCAC10003 (Autochips AC8227L)

TWRP recovery tree for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips **AC8227L** SoC of the
MediaTek MT8127 family, 4 × Cortex-A7, Mali-450 GPU, 1024 × 600 LVDS panel). Stock name: `8227L_demo`.
[Français](README.md)

| Item | Value |
|---|---|
| Manifest | `minimal-manifest-twrp/platform_manifest_twrp_omni`, branch `twrp-9.0` |
| Kernel | **stock** V1.1.21R7 (3.18.79, 2024-05-07), the one the unit runs, `prebuilt/kernel` ([details](prebuilt/README.md)) |
| Partitions | `recovery.fstab` (from the stock `recovery.fstab` and scatter) |
| Theme | `landscape_mdpi` (1024 × 600), French by default |

## Build
CI: `.github/workflows/build-twrp.yml` (Actions tab, "Run workflow"). The build runs in an Ubuntu 18.04 container
(twrp-9.0 host tools); the image is checked (≤ 16 MiB, stock `boot.img` addresses) and published as the
`twrp-8227l-build-<n>` prerelease.

## Before flashing (not tested on a unit)
- Back up the whole eMMC (SP Flash Tool, **Readback** tab only): ready-made list in
  [`scatter/`](scatter/README.en.md).
- Image without a Jancar signature: the LK may refuse it if its policy checks the recovery (red screen). Normal boot
  is not affected. "green" does not tell whether the LK checks. An unsigned TWRP booted from `RECOVERY` on another
  AC8227L unit (not a Jancar).
- Starts with the `/init` of the stock V1.1.21R7 recovery (the TWRP init hangs at coldboot with the stock kernel):
  [docs/RECOVERY.en.md](docs/RECOVERY.en.md), pitfall 16.
- Flash: SP Flash Tool, Download tab, tick **only** `RECOVERY`. Never Format All nor Firmware Upgrade.
- LK boot counter (metazone `0x101A2`): reset to 0 by stock Android; after more than 4 failed boots the LK starts
  the recovery.

## To check on the unit
Colours (`TARGET_RECOVERY_PIXEL_FORMAT` not set), GT928 touch, brightness, USB (adb / MTP), SD card, USB stick.
