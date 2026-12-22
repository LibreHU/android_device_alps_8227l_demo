# TWRP — Jancar JCAC10003 (Autochips AC8227L)

TWRP recovery tree for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips **AC8227L** SoC of the
MediaTek MT8127 family, 4 × Cortex-A7, Mali-450 GPU, 1024 × 600 LVDS panel). Stock name: `8227L_demo`.
[Français](README.md)

Other board: **JAC_8229C2** (720 × 1280 MIPI DSI panel mounted landscape, firmware V1.1.80R6). Since build 16
(`1db2a89`), TWRP rotates the display (`librehu_rotation`) and the touch input (`touchrot`) on a portrait panel
mounted landscape: **not tried yet** on that board ([docs/RECOVERY.en.md](docs/RECOVERY.en.md)).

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

## Status (JCAC10003 unit, 2026-12-22)
**Boots and works** since the fixed build 7 (`nonplat_*contexts` for the stock 8.1 init,
[docs/RECOVERY.en.md](docs/RECOVERY.en.md)). Latest build: **16** (`1db2a89`, 2026-12-16), used on the unit on
2026-12-17 to install a zip. Fixed after a try on the unit: missing CPU temperature (build 10), inverted brightness
(build 11). "To check" = in build 16, no report yet. The features are those of the UJC201 / AC8257 TWRP
([android_device_alps_ac8257_demo](https://github.com/LibreHU/android_device_alps_ac8257_demo/tree/twrp)), adapted.

| Feature | Status |
|---|---|
| Boot from `RECOVERY` (stock kernel, stock init) | OK |
| 1024 × 600 display, touch (factory calibration `pointercal.xml`) | OK |
| Jancar MCU (`/dev/ttyMT1`, `/sbin/jacfix`): version, clock, ACC | OK (version `JCMM30-0-2024.06.09_23:12` read) |
| Status bar: CPU temperature on the left, ACC / handbrake / lights on the right | to check (build 16) |
| Front panel keys + knob (table learnt by Jancar, `/etc/jac8227l_keys.conf`) | to check (build 16) |
| Steering wheel keys | to learn: Advanced > Keys: learn |
| Key navigation (frame on the active element) | to check (build 16) |
| Advanced: vehicle / MCU dashboard, MCU info, keys, USB host / PC | to check (build 16) |
| Texts in 19 languages (all those of TWRP 9.0) | to check (build 16) |
| Backup / restore, "System Image" | to check |

Not taken from the UJC201: "Power info" (no input voltage probe known on this board), boot 32 MiB zips (`BOOTIMG` is
16 MiB, the image fits), BCB on `para` (the AC8227L LK reads `MISC`).

### Front panel keys and knob
The MCU sends each key as a `0x20` frame `[channel, value...]`; `jacfix` looks it up in the table and sends it to
TWRP. Default table = the one Jancar learnt on the JCAC10003 (`/jancar/config/ivi-studykey.ini`), decoded the way
the Jancar service `ivi-services` does.

| Key | MCU value (channel 3, byte 1) | In TWRP |
|---|---|---|
| POWER (short press) | 0..2 | OK (press) |
| NEXT / PREV | 21..25 / 101..105 | element below / above |
| PLAY / PAUSE | 228..232 | OK (press) |
| MUTE, MODE | 79..83, 126..130 | back |
| RADIO, EQ | 194..198, 174..178 | main menu |
| Backlight | 151..155 | screen off / on |
| Knob (channel 2) | byte 2 = 0 (+ direction) / 1 (- direction) | next / previous element, one step per detent |

Other table: Advanced > Keys: learn (`wheelkeys learn`), or a file `/data/media/0/TWRP/jac8227l_keys.conf` (takes
priority). Try without flashing: `adb push jac8227l_keys.conf /tmp/` (read again by `jacfix` within ~1 s).

Turn the steering wheel keys off: Advanced > Keys: steering wheel on / off (`wheelkeys toggle`, or
`wheelkeys off` / `wheelkeys on`). Only the steering wheel channels (5, 6) and the CAN box channel (7) are turned off:
front panel, knob and IR remote keep working. Back to the default table: Advanced > Keys: reset to the default table
(`wheelkeys reset`, deletes the learned table).

## Before flashing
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
