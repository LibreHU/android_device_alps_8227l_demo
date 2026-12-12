# LineageOS 15.1 — Jancar JCAC10003 (Autochips AC8227L)

*Français : [README.md](README.md)*

LineageOS 15.1 tree (Android 8.1, as stock) for the Jancar **JCAC10003** head unit (JAC_829C1 board, Autochips
**AC8227L** SoC of the MediaTek MT8127 family, 4 × Cortex-A7, Mali-450, 1024 × 600 LVDS panel). Stock name:
`8227L_demo`. Part of [LibreHU](https://github.com/LibreHU). **Not tested on a unit.**

| Item | Choice |
|---|---|
| Built | `boot.img` (stock kernel + LineageOS ramdisk) and `system.img` |
| Kernel | **stock** V1.1.21R7 (3.18.79), same firmware as the stock vendor (its Wi-Fi / BT modules need it), `prebuilt/kernel` ([details](prebuilt/README.md)) |
| Vendor | the unit's **stock** partition, never rebuilt (Android 8.1, "VNDK-lite" Treble, 27.0 SELinux policy) |
| Proprietary files | [android_vendor_jancar_8227l_demo](https://github.com/LibreHU/android_vendor_jancar_8227l_demo) (`proprietary-files.txt`, `extract-files.sh`) |
| Binder | 32-bit (stock kernel) |
| Variant | `userdebug` (the LK adds `androidboot.selinux=permissive`) |

## What the tree takes from stock
- stock `boot.img` addresses and header, `os_version` 12.0.0 / patch 2021-10 (TEE);
- `fstab.enableswap` of the stock ramdisk (1 GiB zram, used by the vendor's `init.ac8227l.rc`);
- permissions and properties of the stock V1.1.21R7 `/init.jancar.rc` (MCU UART, `gpios_ioctl`, anti-copy chip, backlight, `i2c-1` / `i2c-2`, sysfs knobs, `/jancar/config`, logo, Bluetooth CarPlay, SpeedPlay) with group `system`, without its daemons or 0666 / 0777 modes;
- factory touch calibration at boot (`librehu_touchcal.sh`: matrix of `/jancar/config/pointercal*.xml` → `gt9xx_props`, like `ivi-services`);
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
```bash
source build/envsetup.sh && lunch lineage_8227l_demo-userdebug && make -j$(nproc) bootimage systemimage
```

Product: `lineage.mk` (LineageOS 15.1 only looks for `device/*/8227l_demo/lineage.mk` after
`lunch lineage_8227l_demo`; the `lineage_8227l_demo.mk` name of the 16.0 and later branches gives "Can not locate
config makefile", first CI build). WebView: Git LFS file of the `external/chromium-webview/prebuilt/arm` project,
fetched by the CI (Git LFS, else GitHub's LFS server) and checked (`unzip -t`).
Jack (the Oreo Java compiler): the CI re-enables TLSv1 / TLSv1.1 in the `java.security` of the container's
OpenJDK 8u372 (else "SSL error when connecting to the Jack server") and gives it 4 GB (`ANDROID_JACK_VM_ARGS`).

## Flashing (once an image exists)
1. Full backup: SP Flash Tool, Readback tab ([`scatter/`](scatter/README.en.md)).
2. `boot.img` to `BOOTIMG`, `system.img` to `ANDROID`: TWRP (Install › Image) or SP Flash Tool (Download, these two
   partitions only). **Never Format All or Firmware Upgrade.**
3. Wipe `data` and `cache` (TWRP) the first time from stock.

Back to stock: put the backup's `boot.img` and `system.img` back.
