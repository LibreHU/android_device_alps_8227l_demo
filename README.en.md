# LineageOS 15.1 — Jancar JCAC10003 (Autochips AC8227L)

*Français : [README.md](README.md)*

LineageOS 15.1 tree (Android 8.1, as stock) for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips
**AC8227L** SoC of the MediaTek MT8127 family, 4 × Cortex-A7, Mali-450, 1024 × 600 LVDS panel). Stock name:
`8227L_demo`. Part of [LibreHU](https://github.com/LibreHU). **Not tested on a unit.**

Other board: **JAC_8229C2** (720 × 1280 MIPI DSI panel mounted landscape, firmware V1.1.80R6): the LibreHU
kernel r78 or later is tried there (boots, screen OK, 2026-12-16, with the unit's stock ramdisk). **This ROM boots there**
(image of 23/12/2026); its functions are not checked one by one yet.

| Item | Choice |
|---|---|
| Built | `boot.img` (LibreHU kernel + LineageOS ramdisk + boot menu), `system.img`, signed TWRP zip (TWRP included) |
| Kernel | CI: **LibreHU AC8227L kernel, branch `main`** (release `latest-main`, `tools/ci/fetch_kernel.py`, since 13/12/2026): same `3.18.79+` vermagic and CRCs as the stock one, so the Wi-Fi / BT modules of the stock vendor load. Home build: `prebuilt/kernel` = **stock** V1.1.21R7 kernel ([details](prebuilt/README.md)) |
| Vendor | the unit's **stock** partition, never rebuilt (Android 8.1, "VNDK-lite" Treble, 27.0 SELinux policy) |
| Proprietary files | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32-bit (stock kernel) |
| Variant | `userdebug` (the LK adds `androidboot.selinux=permissive`) |

**Images published up to and including 22/12/2026 (`5c308e5` and older): do not install them.** The unit restarts again
and again before Android starts: their SELinux policy lacks three names that the policy of the stock vendor uses. They
also lack libraries that the vendor drivers load from `/system` (screen, Wi-Fi, GPS). Found by compiling the
policies with the tool of the ROM and by simulating the library loader, not on a unit.

**First fixed image: 23/12/2026 (`87e54e3`).** It passes the same checks off the unit and boots on a JAC_8229C2; no
feedback yet from a board with firmware V1.1.21R7. First installation: *Format Data* in TWRP.

**Known defects of `87e54e3`**: on the 720 × 1280 panel, picture on its side and touch off (the rotation was only in the
touch part); Bluetooth does not start; Gallery stops at boot.

**Image to take: 23/12/2026, `c36d91e`.** It has the fixes for these defects and puts Bluetooth on the car side (music and
calls of the phone). It boots on a head unit, picture the right way up (23/12/2026). No feedback yet on Gallery, sound,
radio and GPS.

**Known defect of `c36d91e`**: Bluetooth does not start (its chip has no Bluetooth LE, LineageOS stops when it asks about
it). Fixed in the sources, not in a published image yet.

## What the tree takes from stock
- Android 8.1 libraries that the stock vendor loads from `/system`: folder `/system/lib/vndk-sp`
  ([`vndk/`](vndk/Android.mk)), `libion`, `libyuv`, `libxml2`, `libcurl`, HIDL interfaces of Wi-Fi and USB
  (`device.mk`), built by the ROM. The CI refuses an image that lacks one of them
  ([`tools/ci/check_vendor_libs.sh`](tools/ci/check_vendor_libs.sh));
- Android navigation bar: the stock vendor turns it off (`qemu.hw.mainkeys=1`), the ROM turns it back on at boot;
- three SELinux domains (`hal_dvr`, `hal_iap`, `hal_metalogo`) that the policy of the stock vendor expects from the
  system (`sepolicy/`). The CI refuses an image without them ([`tools/ci/check_vendor_policy.sh`](tools/ci/check_vendor_policy.sh));
- a SELinux label for every file of the stock vendor, and a domain for each boot service of the ROM (checked by the same
  script); the MediaTek crash daemon of the vendor (`aee_aedv`) is not started;
- a SELinux type for `/dev/gpios_ioctl` (amplifier mute, video inputs), which LibreHU-service may open;
- stock `boot.img` addresses and header, `os_version` 12.0.0 / patch 2021-10 (TEE); the vendor key service
  gives the TEE the same version, as under stock (`tools/lineage-patches/system_keymaster`);
- `fstab.enableswap` of the stock ramdisk (1 GiB zram, used by the vendor's `init.ac8227l.rc`);
- permissions and properties of the stock V1.1.21R7 `/init.jancar.rc` (MCU UART, `gpios_ioctl`, anti-copy chip, backlight, `i2c-1` / `i2c-2`, sysfs knobs, `/jancar/config`, logo, Bluetooth CarPlay, SpeedPlay) with group `system`, without its daemons or 0666 / 0777 modes;
- factory touch calibration at boot (`librehu_touchcal.sh`: matrix of `/jancar/config/pointercal*.xml` → `gt9xx_props`, like `ivi-services`: `pointercal-<long>x<short>.xml` unless 1024x600, then `pointercal.xml`);
- rotation of the panel chosen at each boot (`librehu_rotation`, `tools/rotation`): MetaZone dword `0x10033` of the unit (as the stock firmware), else the shape of the screen, else 0; SurfaceFlinger and the touch turn by as much (`tools/patch_lineage_sources.sh`); by hand: `setprop persist.librehu.display_rotation 90`, then reboot;
- start of Bluetooth (`tools/lineage-patches/system_bt`): LineageOS sends every chip a command that the stock system does
  not send (`0xFD53`) and waits for the answer without a time limit; it is removed, as in AOSP. The chip has no Bluetooth
  LE and LineageOS stopped when it asked about it: these questions now have an answer. Tried with a simulated chip
  (Bluetooth on, then off, without a crash); to be confirmed on a unit;
- MediaTek crash recorder of the vendor off (`init.librehu.nodump.rc`): after each crash it kept one core busy for several
  minutes. The reports of Android (`/data/tombstones`) stay;
- Bluetooth on the car side (music and calls of the phone, phone book), not on the phone side: same settings and patches as
  the 16.0 and 17.1 branches and the AC8257 ROM (`bluetooth/`, `overlay/packages/apps/Bluetooth`,
  `tools/lineage-patches`). To be confirmed on a unit;
- cameras of the vendor in the old Android API (`tools/lineage-patches/frameworks_av`): the camera of the stock HAL has
  number 5, apps look for number 0 (Gallery stopped at each boot);
- `iptables-wrapper-1.0` and the other network programs that the vendor (`netdagent`) runs in `/system/bin`;
- partition of another unit whose folder does not exist here (`tools/lineage-patches/system_core`): skipped and told in the
  log (`No folder … in this system`), instead of keeping Android on the boot animation. A partition whose folder exists
  (`/data`, `/cache`) still stops the boot when it is damaged;
- image check by the CI: each patch of `tools/lineage-patches` must be **in the built files**, not only in the
  sources ([`tools/ci/check_patches.sh`](tools/ci/check_patches.sh));
- `/dev/backcardrv` and `/dev/video10` nodes of the stock `/ueventd.rc` (`ueventd.ac8227l.rc`) for the vendor reverse camera;
- reset of the LK boot counter after each boot (`mtz_bootok`, MetaZone `0x101A2`);
- screen that stays on and no lock screen (overlay of `SettingsProvider`, `librehu/boot/librehu_screen.sh` for units already
  installed): Android switched it off after 60 seconds, and the touch panel cannot wake this unit up;
- no telephony without a modem (`librehu/boot/librehu_modem.sh`): the stock vendor declares a radio that does not exist and
  the Phone app waited for it without end; by hand: `setprop persist.librehu.radio on`, then reboot;
- density 160, device name `8227L_demo`.

Known pitfalls and differences from the AC8257: [docs/RECOVERY.en.md](docs/RECOVERY.en.md).

## Build
CI: `.github/workflows/lineage-build.yml`, started **by hand** (Actions tab, "Run workflow"), Ubuntu 18.04
container. This container has **Python 3.6**: the tools the CI runs in it (`tools/bootmenu/mkboot.py`,
`tools/make_flashable_zip.py`, `tools/ci/*.py`) must use nothing newer. Example: `gzip.compress(..., mtime=0)` is
Python 3.8, `mkboot.py` goes through `gzip.GzipFile(mtime=0)` (builds of 13/12/2026 at 12:17 failed right after
`system.img`). GitHub actions in their Node 24 versions since 14/12/2026 (`checkout@v5`, `cache@v5`,
`upload-artifact@v6`).

Since 23/12/2026 the CI first builds what LibreHU adds or patches (a mistake shows in minutes), with a 20 GB `ccache`.
The `…-build-log` artifact holds `build.log` and `build-info/`: exact revision of every source (`manifest.xml`), cache
statistics, time per file. If a check refuses the images, they stay 3 days in the `…-REFUSED-do-not-flash` artifact to
find out why: **do not flash them**. A second run waits for the end of the first one.

At home:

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
Each build of the CI (`lineage-build.yml`) publishes by itself (`publish` option, ticked by default) the release `lineage-15.1-8227l-<date>-<sha>`:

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

Signing: LibreHU release keys if the repository secret `LIBREHU_ROM_KEYS_B64` exists (set on 13/12/2026;
[`tools/ci/use_release_keys.sh`](tools/ci/use_release_keys.sh)), AOSP test keys otherwise. The release notes say
which. They are the same keys as the UJC201 (AC8257) ROMs. With the release keys:
- system apps signed with LibreHU's keys (`platform`, `shared`, `media`…); the CI checks that `framework-res.apk`
  carries LibreHU's `platform` certificate;
- `otacerts.zip` (certificates the Updates app accepts) = LibreHU's `releasekey` only, checked by the CI;
- zip whole-file signed (`signapk -w`) with `releasekey`.

Check a downloaded zip (Linux, WSL or macOS). A whole-file signature is not in `META-INF/CERT.RSA` (there is none):
it sits at the end of the zip comment, followed by a 6-byte footer (signature start, `0xffff`, comment size), where
`RecoverySystem.verifyPackage` reads it.

```bash
Z=LibreHU-LineageOS-<version>-8227l_demo-<date>-<sha>.zip
read -r SS FF CS <<<"$(tail -c 6 "$Z" | od -An -tu2 -v)"
tail -c "$SS" "$Z" | head -c $((SS-6)) | openssl pkcs7 -inform DER -print_certs | openssl x509 -noout -subject -fingerprint -sha256
```

`FF` must be 65535. Expected with the release keys: `CN = LibreHU ROM releasekey`, SHA-256 fingerprint
`00:E0:EE:94:59:2E:E9:1E:F7:40:04:EF:5B:5D:AE:48:C2:E7:EF:C1:EC:30:37:22:7F:7C:48:F9:1D:01:82:1C`; AOSP test keys:
`A4:0D:A8:0A:59:D1:70:CA:A9:50:CF:15:C1:8C:45:4D:47:A3:9B:26:98:9D:8B:64:0E:CD:74:5B:A7:1B:F5:DC`.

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
