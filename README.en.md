# LineageOS 15.1 — Jancar JCAC10003 (Autochips AC8227L)

*Français : [README.md](README.md)*

LineageOS 15.1 tree (Android 8.1, as stock) for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips
**AC8227L** SoC of the MediaTek MT8127 family, 4 × Cortex-A7, Mali-450, 1024 × 600 LVDS panel). Stock name:
`8227L_demo`. Part of [LibreHU](https://github.com/LibreHU). **Not tested on a unit.**

| Item | Choice |
|---|---|
| Built | `boot.img` (LibreHU kernel + LineageOS ramdisk + boot menu), `system.img`, signed TWRP zip (TWRP included) |
| Kernel | CI: **LibreHU AC8227L kernel, branch `main`** (release `latest-main`, `tools/ci/fetch_kernel.py`, since 13/12/2026): same `3.18.79+` vermagic and CRCs as the stock one, so the Wi-Fi / BT modules of the stock vendor load. Home build: `prebuilt/kernel` = **stock** V1.1.21R7 kernel ([details](prebuilt/README.md)) |
| Vendor | the unit's **stock** partition, never rebuilt (Android 8.1, "VNDK-lite" Treble, 27.0 SELinux policy) |
| Proprietary files | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32-bit (stock kernel) |
| Variant | `userdebug` (the LK adds `androidboot.selinux=permissive`) |

## What the tree takes from stock
- stock `boot.img` addresses and header, `os_version` 12.0.0 / patch 2021-10 (TEE);
- `fstab.enableswap` of the stock ramdisk (1 GiB zram, used by the vendor's `init.ac8227l.rc`);
- permissions and properties of the stock V1.1.21R7 `/init.jancar.rc` (MCU UART, `gpios_ioctl`, anti-copy chip, backlight, `i2c-1` / `i2c-2`, sysfs knobs, `/jancar/config`, logo, Bluetooth CarPlay, SpeedPlay) with group `system`, without its daemons or 0666 / 0777 modes;
- factory touch calibration at boot (`librehu_touchcal.sh`: matrix of `/jancar/config/pointercal*.xml` → `gt9xx_props`, like `ivi-services`: `pointercal-<long>x<short>.xml` unless 1024x600, then `pointercal.xml`);
- rotation of the panel chosen at each boot (`librehu_rotation`, `tools/rotation`): MetaZone dword `0x10033` of the unit (as the stock firmware), else the shape of the screen, else 0; SurfaceFlinger and the touch turn by as much (`tools/patch_lineage_sources.sh`); by hand: `setprop persist.librehu.display_rotation 90`, then reboot;
- `/dev/backcardrv` and `/dev/video10` nodes of the stock `/ueventd.rc` (`ueventd.ac8227l.rc`) for the vendor reverse camera;
- reset of the LK boot counter after each boot (`mtz_bootok`, MetaZone `0x101A2`);
- density 160, device name `8227L_demo`.

Known pitfalls and differences from the AC8257: [docs/RECOVERY.en.md](docs/RECOVERY.en.md).

## Build
CI: `.github/workflows/lineage-build.yml`, started **by hand** (Actions tab, "Run workflow"), Ubuntu 18.04
container. At home:

```bash
repo init -u https://github.com/LineageOS/android.git -b lineage-15.1
```
Add the tree (`device/alps/8227l_demo`, branch `lineage-15.1`) and the vendor (`vendor/jancar/8227l_demo`, branch
`main`) in `.repo/local_manifests`, `repo sync`, then:

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
It also patches the sources with `tools/lineage-patches/` (patches of the AC8257 ROM): inverted brightness of the
Jancar LED driver (`ro.librehu.backlight_inverted`, 0 = brightest).
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

Product: `lineage.mk` (LineageOS 15.1 only looks for `device/*/8227l_demo/lineage.mk` after
`lunch lineage_8227l_demo`; the `lineage_8227l_demo.mk` name of the 16.0 and later branches gives "Can not locate
config makefile", first CI build). WebView: Git LFS file of the `external/chromium-webview/prebuilt/arm` project,
fetched by the CI (Git LFS, else GitHub's LFS server) and checked (`unzip -t`).
Jack (the Oreo Java compiler): the CI re-enables TLSv1 / TLSv1.1 in the `java.security` of the container's
OpenJDK 8u372 (else "SSL error when connecting to the Jack server") and gives it 4 GB (`ANDROID_JACK_VM_ARGS`).

## TWRP zip, boot menu and over-the-air updates
The CI (`lineage-build.yml`, `publish` option ticked) publishes the release `lineage-15.1-8227l-<date>-<sha>`:

| File | Content |
|---|---|
| `LibreHU-LineageOS-15.1-8227l_demo-<date>-<sha>.zip` | TWRP zip: `system`, `boot` with boot menu, latest 8227L TWRP |
| `boot-bootmenu.img` | `boot.img` + LibreHU boot menu ([`tools/bootmenu`](tools/bootmenu)) |
| `boot-bootmenu-stockkernel.img` | same boot with the **stock** V1.1.21R7 kernel: way back if the LibreHU kernel does not boot |
| `system.img.zst` | raw image (SP Flash Tool, or TWRP Install › Image) |
| `build.prop`, `SHA256SUMS` | build properties, sha256 sums |

The zip ([`tools/make_flashable_zip.py`](tools/make_flashable_zip.py), installer
[`tools/flashable/update-binary.sh`](tools/flashable/update-binary.sh)):
1. refuses another unit: it needs the LibreHU 8227L TWRP (`ro.librehu.twrp` = `8227L-…`) or
   `ro.product.device` = `8227L_demo`;
2. backs up `BOOTIMG` and `RECOVERY` to `LibreHU/backup` (internal storage) before writing them;
3. writes `system` in 1 GiB chunks and checks the sha256 of each chunk;
4. writes `boot-bootmenu.img` to `BOOTIMG` (LibreHU kernel and boot menu, always);
5. writes its 8227L TWRP to `RECOVERY` **only if it is newer** than the installed one (build number `8227L-b<N>`),
   then reads it back. File `LibreHU/keep-recovery` on internal storage: TWRP never touched;
6. removes the maker's apps of `/vendor/app` (TXZ, EasyConnection, SpeedPlay, Autochips CarPlay, timacarnet,
   factory tools, MTKLogger), MediaTek's RRO of `/vendor/overlay` and the apps of `/jancar/oem/app`, **after** a
   backup read back in `LibreHU/backup/vendor-cleanup-<date>` (with an English `README.md` and `restore.sh`,
   [`tools/flashable/vendor-cleanup/`](tools/flashable/vendor-cleanup/README.md)). No room or a different copy:
   nothing is removed. File `LibreHU/keep-vendor-apps`: nothing is removed. The RRO values this unit needs
   (navigation bar, tethering, Wi-Fi) are in the ROM's overlay. No dm-verity on `VENDOR` on the 8227L (fstab:
   `wait`): boot is not affected;
7. does not touch `data`.

Boot menu: a ramdisk program (it becomes `/init`, the LineageOS init becomes `/init.stock`). It works with the stock
kernel.

Signing: LibreHU release keys if the repository secret `LIBREHU_ROM_KEYS_B64` exists
([`tools/ci/use_release_keys.sh`](tools/ci/use_release_keys.sh)), AOSP test keys otherwise. The release notes say
which.

Updates: LineageOS Updater app, `updater.json` feed of the release `lineage-15.1-8227l-ota`
([`overlay/packages/apps/Updater`](overlay/packages/apps/Updater), [`tools/ci/publish_release.sh`](tools/ci/publish_release.sh)).
The Updater only offers a newer build of the same LineageOS version. It checks the zip signature with the OTA
certificates of the installed system (`RecoverySystem.verifyPackage`): a build signed with the test keys does not
receive a build signed with the release keys. That first switch is done in TWRP, with a `data` wipe (the system app
signatures change).

## Debugging (first builds, to remove once the ROM is stable)
Owner's request (13/12/2026): adb and as many logs as possible while the ROM is not stable.
- **adb from boot, without authorization, `adb root` allowed** (`persist.sys.usb.config=adb`, `ro.adb.secure=0`,
  `persist.sys.root_access=2`): anyone plugged into the unit's USB gets a root shell.
- **logpersist**: every logcat buffer (kernel included, `ro.logd.kernel=true`, 4 MiB per buffer) kept across reboots
  in `/data/misc/logd/` (`adb shell logpersist.cat`, or from TWRP).
- **`librehu_bootlog`** ([`debug/`](debug/librehu_bootlog.sh)): at each boot, kernel log of the previous boot (pstore
  `console-ramoops`, `pmsg-ramoops`, `/proc/last_kmsg`), dmesg, properties, logcat, tombstones in
  `/data/misc/librehu/logs/boot-NNNNNN` (last 10), copied to `/sdcard/LibreHU/logs`: `adb pull /sdcard/LibreHU/logs`.
- **No Rescue Party** (`persist.sys.disable_rescue=true`): a boot loop does not ask to wipe `/data`.

## Flashing
1. Full backup: SP Flash Tool, Readback tab ([`scatter/`](scatter/README.en.md)).
2. Flash the LibreHU 8227L TWRP (release `twrp-8227l-build-<N>`, branch `TWRP`), boot into it.
3. Install the zip (TWRP › Install). First time from stock: wipe `data` and `cache`.

Without TWRP: `boot-bootmenu.img` to `BOOTIMG`, `system.img` to `ANDROID`, with SP Flash Tool
(Download, these two partitions only). **Never Format All or Firmware Upgrade.**

Back to stock: put the backup's `boot.img` and `system.img` back.
