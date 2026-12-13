# Why LibreHU removed these files

The LibreHU LineageOS zip for the Jancar JCAC10003 (Autochips AC8227L) removes the head unit maker's apps and
MediaTek's framework overlay on purpose. Each removed file is in this folder, with its permissions, owner, SELinux
context and SHA-256 (`files.txt`). `restore.sh` puts everything back.

LibreHU follows a zero-trust rule: closed-source code that LibreHU does not need, that conflicts with it or that can
talk to the network is not left running on the head unit.

## What was removed

### 1. Every app of the vendor partition (`/vendor/app/*`)
These are apps of the stock firmware. On firmware V1.1.21R7 (the exact list depends on the firmware, see `files.txt`):

| Folder | Package | What it is |
|---|---|---|
| `TXZSmartWakeUp`, `TXZOverseaAdapter`, `TXZAIPal` | `com.txznet.*` | TXZ voice assistant, wake word and cloud speech services (about 230 MB) |
| `EasyConnection` | `com.carbit.ios` | CarbitLink phone projection |
| `SpeedPlay` | `com.suding.speedplay` | SpeedPlay phone projection |
| `timacarnet` | `com.tima.carnet.vt` | Tima car network service |
| `ivi-CarPlay` | `com.autochips.carplayapp` | Autochips CarPlay app of the stock firmware |
| `ivi-autotest-Client`, `ivi-burn` | `com.jan.autotest`, `com.jancar.monster` | Jancar factory test and burn-in tools |
| `MTKLoggerProxy` | `com.mediatek.mtklogger.proxy` | MediaTek log tool |

- LibreHU replaces them: LibreHU-service (MCU, audio chip, steering wheel keys, settings), LibreHU Launcher, Phone, FM,
  Android Auto, LibreHU CarPlay, and the LineageOS apps.
- Several of them talk to cloud services (TXZ voice, phone projection apps). The factory tools write hardware
  settings. None of them is needed by LineageOS.

### 2. MediaTek's framework overlay (`/vendor/overlay/framework-res__auto_generated_rro.apk`)
A static runtime resource overlay on Android's `framework-res`. It is applied on top of LineageOS's own settings and
changes them: automatic brightness offered (this head unit has no light sensor), screen turned on when the power is
unplugged, multi-user UI with 4 users, and telephony values for a Wi-Fi-only unit.
The values that this unit needs are in LibreHU's own overlay instead: the on-screen navigation bar, the tethering
interfaces (`ap\d`, `rndis\d`, plus `bt-pan` and `bt-dun`), dual band and background scan Wi-Fi, and the headset
jack input events.
The other overlay of `/vendor/overlay` (`SysuiDarkTheme`) is kept.

### 3. The apps of the `jancar` partition (`/jancar/oem/app/*`, when present)
Voice assistant and factory tools on some firmwares (empty on V1.1.21R7). LineageOS does not install them (it has no
`/oem`); they only take space.

## What is kept
The HALs, libraries, firmware and init scripts of `/vendor` (LineageOS needs them), `SysuiDarkTheme`, and
`/jancar/config` (touch calibration and front panel keys, read by LibreHU-service).

## Put everything back
From TWRP (Advanced > Terminal, or `adb shell` while TWRP runs):

```
sh /data/media/0/LibreHU/backup/<this folder>/restore.sh
```

It mounts `vendor` and `jancar`, copies the files back, sets their permissions, owner and SELinux context, and checks
each SHA-256. Then create `LibreHU/keep-vendor-apps` in the internal storage, or the next LibreHU zip removes them
again:

```
touch /data/media/0/LibreHU/keep-vendor-apps
```
