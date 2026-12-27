# LineageOS 17.1 — Jancar JCAC10003 (Autochips AC8227L)

*Français : [README.md](README.md)*

LineageOS 17.1 tree (Android 10, on the stock Android 8.1 vendor) for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips
**AC8227L** SoC of the MediaTek MT8127 family, 4 × Cortex-A7, Mali-450, 1024 × 600 LVDS panel). Stock name:
`8227L_demo`. Part of [LibreHU](https://github.com/LibreHU). **Not tested on a unit.**

> **Branch `lineage-17.1` (Android 10, experimental)**, made from `lineage-16.0` on 12/12/2026.
> Differences from 16.0:
> - `TARGET_FLATTEN_APEX := true` (3.18 kernel, no dm-verity per APEX);
> - fuseblk: `TARGET_USES_PREBUILT_VENDOR_SEPOLICY` + `TARGET_HAS_FUSEBLK_SEPOLICY_ON_VENDOR` (the LineageOS 17.1
>   mechanism, as on the AC8257 tree), on top of `tools/patch_lineage_sources.sh`;
> - Android 10 first-stage init: mounts `system` from the DT fstab (ODMDTBO of the LK), then switches root to it;
>   Android 10 always builds `system.img` with the root layout (nothing to set);
> - stock 8.1 vendor policy: the Android 10 init still reads `nonplat_sepolicy.cil` and keeps the `27.0` mapping
>   (checked in `system/core/init/selinux.cpp` and `system/sepolicy` of lineage-17.1);
> - Android 10 privileged permission list (`librehu/privileged-permissions-android10.txt`);
> - SELinux: the types of `/system` files carry the `system_file_type` attribute (required by the Android 10 `sepolicy_tests`);
> - CI: same `lineage-build.yml`, `lineage-17.1` sources, releases `lineage-17.1-8227l-<date>-<sha>`.

| Item | Choice |
|---|---|
| Built | `boot.img` (LibreHU kernel + LineageOS ramdisk + boot menu), `system.img`, signed TWRP zip (TWRP included) |
| Kernel | CI: **LibreHU AC8227L kernel, branch `main`** (release `latest-main`, `tools/ci/fetch_kernel.py`, since 13/12/2026): same `3.18.79+` vermagic and CRCs as the stock one, so the Wi-Fi / BT modules of the stock vendor load. Home build: `prebuilt/kernel` = **stock** V1.1.21R7 kernel ([details](prebuilt/README.md)) |
| Vendor | the unit's **stock** partition, never rebuilt (Android 8.1, "VNDK-lite" Treble, 27.0 SELinux policy) |
| Proprietary files | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32-bit (stock kernel) |
| Variant | `userdebug` (the LK adds `androidboot.selinux=permissive`) |

**Images published up to and including 22/12/2026 (`845c610` and older): do not install them.** The unit restarts again
and again before Android starts: their SELinux policy lacks three names that the policy of the stock vendor uses. The
vendor drivers (display, sound, Wi-Fi, camera) do not find the Android 8.1 libraries they need there either. Found by
compiling the policies as the unit does and by simulating the library loader, not on a unit.

**Image of 23/12/2026 (`b80162c`): do not install it.** Never tried on a head unit, but it has the defects of the 16.0 image
of the same day: no picture on the panel, Bluetooth that stops. The software codecs of Android 10 (sound and video) do not
start there either. Fixed in the next image.

**Image of 23/12/2026, evening (`bc01b9a`):** tried on a head unit, the panel shows Android and Bluetooth works. Wi-Fi does not turn on, and
LibreHU-service reaches neither the MCU nor the sound processor. Fixed in the next images, not tried on a head unit yet.

**Image of 25/12/2026 (`949a78c`):** tried on a head unit. The codec service of the vendor stops at each start; Android Auto and
Bluetooth hang, and Wi-Fi Direct does not open again once closed. Fixed in the next image, not tried on a head unit yet.

## What the tree takes from stock
- Bluetooth on the car side (music and calls of the phone, phone book) and not on the phone side: same settings and patches
  as the AC8257 ROM (`bluetooth/`, `overlay/packages/apps/Bluetooth`, `tools/lineage-patches`); the stock audio HAL has the
  keys `atc_hfp_enable`, `atc_hfp_set_sampling_rate` and `Set_BT_Phone_Volume`. Not tried yet;
- Android navigation bar: the stock vendor turns it off (`qemu.hw.mainkeys=1`), the ROM turns it back on (`PRODUCT_PRODUCT_PROPERTIES`, read last);
- three SELinux domains (`hal_dvr`, `hal_iap`, `hal_metalogo`) that the policy of the stock vendor expects from the
  system (`sepolicy/`). The CI refuses an image without them ([`tools/ci/check_vendor_policy.sh`](tools/ci/check_vendor_policy.sh));
- a SELinux label for every file of the stock vendor, and a domain for each boot service of the ROM (checked by the same
  script); the MediaTek crash daemon of the vendor (`aee_aedv`) is not started;
- MCU port (`/dev/ttyMT1`) and amplifier mute (`/dev/gpios_ioctl`) kept for LibreHU-service: group `oem_2950`, given by
  its signature permission `org.librehu.permission.MCU_PORT` alone (`librehu/permissions/librehu-mcu-port.xml`), and a
  SELinux type for `/dev/gpios_ioctl`. The sound processor is on `/dev/i2c-3`, already open in the stock vendor: the
  service looks for the one of the board at each start;
- Wi-Fi: the `wpa_supplicant` of the stock vendor (Android 8.1) stops without its files in `/data/misc/wifi`, which
  Android 9 and 10 no longer create; the ROM creates them at boot (`rootdir/etc/init.librehu.wificonf.rc`). It also stops
  when it starts before `wlan0` exists, which is the order of Android 9 and 10: the ROM goes back to the order of 8.1
  (`tools/lineage-patches/frameworks_opt_net_wifi`, 0002). To be confirmed on a unit;
- Wi-Fi Direct (wireless Android Auto): the `wpa_supplicant` 1.0 of the vendor cannot remove this interface. Android left it
  open, then refused to open it again; it now uses it as it is, as Android 8.1 did
  (`tools/lineage-patches/frameworks_opt_net_wifi`, 0003). Tried on a PC, to be confirmed on a unit;
- GPS: the `mnld` program of the vendor destroys the same lock twice, for which Android 9 and later stop a program. It runs as an
  Android 8.1 program (`TARGET_PROCESS_SDK_VERSION_OVERRIDE`, a LineageOS setting). Same remark;
- codecs: the `android.hardware.media.omx@1.0-service` of the vendor reads the system call list of Android 10 with its Android 8.1
  library, which takes one `@include` only. The list now has one, with the same calls allowed
  (`tools/lineage-patches/frameworks_av`, 0004). The CI refuses an image that this service cannot read. Same remark;
- the `ioctl` commands of the display, graphics memory and GPU drivers on `/proc` (`mtk_mdp_cmdq`, `M4U_device`, `ged`,
  `lk_env`): Android 10 lets none through without a list (`sepolicy/private/vendor_proc_ioctl.te`);
- folder `/jancar` at the root of the system image (`BOARD_ROOT_EXTRA_FOLDERS`): on Android 10 this root is read-only and
  the stock vendor mounts the `jancar` partition there; without it the unit stays on the logo. Checked by the CI
  ([`tools/ci/check_mount_points.sh`](tools/ci/check_mount_points.sh)). Same for `/protect_f` and `/protect_s`, empty on the
  JCAC10003: the vendor of other AC8227L units mounts a partition there (XY Auto 9520: `PROTECT_F`);
- stock `boot.img` addresses and header, `os_version` 12.0.0 / patch 2021-10 (TEE);
- `fstab.enableswap` of the stock ramdisk (1 GiB zram, used by the vendor's `init.ac8227l.rc`);
- permissions and properties of the stock V1.1.21R7 `/init.jancar.rc` (MCU UART, `gpios_ioctl`, anti-copy chip, backlight, `i2c-1` / `i2c-2`, sysfs knobs, `/jancar/config`, logo, Bluetooth CarPlay, SpeedPlay) with group `system`, without its daemons or 0666 / 0777 modes;
- factory touch calibration at boot (`librehu_touchcal.sh`: matrix of `/jancar/config/pointercal*.xml` → `gt9xx_props`, like `ivi-services`: `pointercal-<long>x<short>.xml` unless 1024x600, then `pointercal.xml`);
- rotation of the panel chosen at each boot (`librehu_rotation`, `tools/rotation`): MetaZone dword `0x10033` of the unit (as the stock firmware), else the shape of the screen, else 0; SurfaceFlinger and the touch turn by as much (`tools/patch_lineage_sources.sh`); by hand: `setprop persist.librehu.display_rotation 90`, then reboot;
- start of Bluetooth (`tools/lineage-patches/system_bt`): LineageOS sends every chip a command that the stock system does
  not send (`0xFD53`) and waits for the answer without a time limit; it is removed, as in AOSP. The chip has no Bluetooth
  LE and LineageOS stopped when it asked about it: these questions now have an answer. Tried with a simulated chip
  (Bluetooth on, then off, without a crash); to be confirmed on a unit;
- Bluetooth started again after a crash: the messages service (`MapClientService`), stopped without having been started, crashed
  the app again in a loop; same code as Android 11 (`tools/lineage-patches/packages_apps_Bluetooth`, 0002);
- MediaTek crash recorder of the vendor off (`init.librehu.nodump.rc`): after each crash it kept one core busy for several
  minutes. The reports of Android (`/data/tombstones`) stay;
- frames sent to the panel (`tools/lineage-patches/frameworks_native`): since Android 9, SurfaceFlinger asks the composer
  to present without validating; the one of this vendor (Android 8.1) answers "no error" and sends nothing. Each frame is
  now validated. Tried with the vendor library: 0 frames out of 60 before, 60 out of 60 after;
- partition of another unit whose folder does not exist here (`tools/lineage-patches/system_core`): skipped and told in the
  log (`No folder … in this system`), instead of keeping Android on the boot animation. A partition whose folder exists
  (`/data`, `/cache`) still stops the boot when it is damaged;
- image check by the CI: each patch of `tools/lineage-patches` must be **in the built files**, not only in the
  sources, and the libraries of `vndk-27` must be the stock copies ([`tools/ci/check_patches.sh`](tools/ci/check_patches.sh));
- `/dev/backcardrv` and `/dev/video10` nodes of the stock `/ueventd.rc` (`ueventd.ac8227l.rc`) for the vendor reverse camera;
- reset of the LK boot counter after each boot (`mtz_bootok`, MetaZone `0x101A2`);
- screen that stays on and no lock screen (overlay of `SettingsProvider`, `librehu/boot/librehu_screen.sh` for units already
  installed): Android switched it off after 60 seconds, and the touch panel cannot wake this unit up;
- no telephony without a modem (`librehu/boot/librehu_modem.sh`): the stock vendor declares a radio that does not exist and
  the Phone app waited for it without end; by hand: `setprop persist.librehu.radio on`, then reboot;
- density 160, device name `8227L_demo`.

Known pitfalls and differences from the AC8257: [docs/RECOVERY.en.md](docs/RECOVERY.en.md).

## Android 10 on an 8.1 vendor
- `ro.vndk.lite=true` set from the system side (`system.prop`): Pie normally writes it into the vendor.
- **Android 8.1 libraries for the stock vendor** ([`vndk/vndk-27.mk`](vndk/vndk-27.mk)): its programs were built with the
  Android 8.1 `/system` and almost none of them loads with the one of Android 10. They get their own copies in
  `/system/lib/vndk-27` and `/system/lib/vndk-sp-27`, apart from those of the system: the AOSP copy
  (`prebuilts/vndk/v27`, already in the LineageOS sources), and the stock version where MediaTek changed it
  ([`proprietary-files-vndk27.txt`](proprietary-files-vndk27.txt)). The loader takes them thanks to
  [`tools/lineage-patches/system_core`](tools/lineage-patches/system_core) (`ld.config.vndk_lite.txt`). The vendor
  sees an exact list of names among the libraries of the system: the loader prefers a library that is already loaded,
  and a name present on both sides mixed two Android versions (camera lost). The CI refuses an image that lacks a
  library or opens such a name ([`tools/ci/check_vendor_libs.sh`](tools/ci/check_vendor_libs.sh)). **Still start with
  15.1**, same version as the vendor.
- **Keymaster**: the keymaster 3.0 of the stock vendor (TEE, `keystore.ac8227l.so`) loads with the libraries above and
  is used first, as on the stock system. `keymaster/` stays as a spare: a software keymaster (`SoftKeymasterDevice` +
  the 3.0 wrapper of `keystore`, AOSP `android-9.0.0_r1`) in `/system/lib/hw`, taken by the vendor service when its own
  fails to load.
- **LibreHU apps** in `/system/priv-app` (`librehu/`, APKs downloaded by `librehu/fetch_apks.sh`, run by the CI):
  service, launcher, OTA, ViPER4Android, phone, FM, widgets, steering wheel keys, sources, Android Auto, CarPlay, with the
  whitelist of their privileged permissions (`ro.control_privapp_permissions=log` like the stock) and
  `librehu_grants`; ViPER4Android replaces AudioFX, its driver is put in `/vendor` by the zip. KernelSU Next
  (32-bit build of LibreHU), LibreHU Helper and Aurora Store: ordinary apps installed at the first boot
  (`librehu_userapps`). As on the UJC201, the LibreHU apps and ViPER4Android have the KernelSU root by default
  (`librehu/ksugrant`); a refusal made in KernelSU Next is kept, and any other app is allowed there by hand. No
  LibreHU Disc (no drive). The service
  comes from its beta channel, the only one that knows the JCAC10003 (`jancar-jc-8227l`, not tried on a unit). Apps target Android 9:
  nothing in 15.1.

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
repo init -u https://github.com/LineageOS/android.git -b lineage-17.1
```
Add the tree (`device/alps/8227l_demo`, branch `lineage-17.1`) and the vendor (`vendor/jancar/8227l_demo`, branch
`main`) in `.repo/local_manifests`, `repo sync`, then:

```bash
device/alps/8227l_demo/tools/patch_lineage_sources.sh
```
It also patches the sources with `tools/lineage-patches/` (patches of the AC8257 ROM): inverted brightness of the
Jancar LED driver (`ro.librehu.backlight_inverted`, 0 = brightest), no Wi-Fi scan while a Wi-Fi Direct group is up, AOSP 10 SystemUI crash.
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

## TWRP zip, boot menu and over-the-air updates
Each build of the CI (`lineage-build.yml`) publishes by itself (`publish` option, ticked by default) the release `lineage-17.1-8227l-<date>-<sha>`:

| File | Content |
|---|---|
| `LibreHU-LineageOS-17.1-8227l_demo-<date>-<sha>.zip` | TWRP zip: `system`, `boot` with boot menu, latest 8227L TWRP |
| `boot-bootmenu.img` | `boot.img` + LibreHU boot menu ([`tools/bootmenu`](tools/bootmenu)) |
| `boot-bootmenu-stockkernel.img` | same boot with the **stock** V1.1.21R7 kernel: way back if the LibreHU kernel does not boot |
| `system.img.zst` | raw image (SP Flash Tool, or TWRP Install › Image) |
| `build.prop`, `SHA256SUMS` | build properties, sha256 sums |

**TWRP b16 compatibility.** If an older ZIP reports `system ( bytes) larger than the partition`,
the image size is missing. Do not format Data or repartition in response to that message.
The fix from 15.1 (`2873afd`) extracts files by exact name, checks sizes and selects a `dd`
that supports `conv=notrunc`. Previously signed ZIPs remain unchanged.
Run `python3 tools/flashable/test_install.py` to test with synthetic files, including ViPER
driver installation and the `LibreHU/no-viper` opt-out.

The boot menu has native layouts for 1024 × 600, 1280 × 720 and 1280 × 800. It uses
[`build.sh --single`](https://github.com/LibreHU/android_kernel_autochips_AC8227L/tree/4aa66db66/tools/ac8227l/bootmenu)
for the LineageOS ramdisk. Boot still needs verification on each board.

The zip ([`tools/make_flashable_zip.py`](tools/make_flashable_zip.py), installer
[`tools/flashable/update-binary.sh`](tools/flashable/update-binary.sh)):
1. refuses another unit: it needs the LibreHU 8227L TWRP (`ro.librehu.twrp` = `8227L-…`) or
   `ro.product.device` = `8227L_demo`;
2. backs up `BOOTIMG` and `RECOVERY` to `LibreHU/backup` (internal storage) before writing them;
3. writes `system` in 1 GiB chunks and checks the SHA-256 of the entire image read back from the partition;
4. writes `boot-bootmenu.img` to `BOOTIMG` (LibreHU kernel and boot menu, always);
5. writes its 8227L TWRP to `RECOVERY` **only if it is newer** than the installed one (build number `8227L-b<N>`),
   then reads it back. File `LibreHU/keep-recovery` on internal storage: TWRP never touched;
6. puts the ViPER4Android RE driver (32-bit ViPERFX_RE, `tools/fetch_viper.sh`) in `/vendor/lib/soundfx`; the
   effect is declared by the ROM's `/system/etc/audio_effects.conf` ([`configs/`](configs/audio_effects.conf),
   read by the libeffects of the 8.1 vendor). File `LibreHU/no-viper`: driver never touched;
7. removes the maker's apps of `/vendor/app` (TXZ, EasyConnection, SpeedPlay, Autochips CarPlay, timacarnet,
   factory tools, MTKLogger), MediaTek's RRO of `/vendor/overlay` and the apps of `/jancar/oem/app`, **after** a
   backup read back in `LibreHU/backup/vendor-cleanup-<date>` (with an English `README.md` and `restore.sh`,
   [`tools/flashable/vendor-cleanup/`](tools/flashable/vendor-cleanup/README.md)). No room or a different copy:
   nothing is removed. File `LibreHU/keep-vendor-apps`: nothing is removed. The RRO values this unit needs
   (navigation bar, tethering, Wi-Fi) are in the ROM's overlay. No dm-verity on `VENDOR` on the 8227L (fstab:
   `wait`): boot is not affected;
8. does not touch `data`.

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

Updates: LineageOS Updater app, `updater.json` feed of the release `lineage-17.1-8227l-ota`
([`overlay/packages/apps/Updater`](overlay/packages/apps/Updater), [`tools/ci/publish_release.sh`](tools/ci/publish_release.sh)).
The Updater only offers a newer build of the same LineageOS version. It checks the zip signature with the OTA
certificates of the installed system (`RecoverySystem.verifyPackage`): a build signed with the test keys does not
receive a build signed with the release keys. That first switch is done in TWRP, with a `data` wipe (the system app
signatures change).

## Debugging (first builds, to remove once the ROM is stable)
Owner's request (13/12/2026): adb and as many logs as possible while the ROM is not stable.
- **adb from boot, without authorization** (`persist.sys.usb.config=adb`, `ro.adb.secure=0`): anyone plugged into the
  unit's USB gets a shell. `adb root`: to allow in the Developer options (LineageOS 17.1 no longer has a property for it).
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
