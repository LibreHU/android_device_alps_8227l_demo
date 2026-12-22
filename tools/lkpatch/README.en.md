# lkpatch — patched LK for Jancar head units: AC8227L (JCAC10003, JCAC10S08) and AC8257 (UJC201)

*Français : [README.md](README.md)*

Makes a patched copy of **your unit's** LK (bootloader) from your backup. Same tool in the browser, nothing to
install: [librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html) (the file stays on your computer;
same options, same refusals, the same file byte for byte, and its "Details" show the lines of `lkpatch.py`).

> **Experimental.** The produced LK starts on one JCAC10003 unit (JAC_8229C2, V1.1.80R6), with the default options.
> Not tried on a unit yet: the V1.1.21R7 and JCAC10S08 LKs made by this script, any UJC201 LK, and `--logo-wait`.
> Those are checked on their stock LK, and the added code is run in an emulator (unicorn) with the LK's real functions.
> The preloader is never touched: SP Flash Tool can always write the stock LK back.

## What it changes (AC8227L)

| Stock LK | Patched LK |
|---|---|
| `reboot recovery` sets an RTC flag the LK never clears: recovery at every start, even after a reflash | the flag works once |
| a `boot-recovery` command left in `MISC`: same loop | the command works once (the recovery arguments stay) |
| MetaZone counter `0x101A2`: recovery forced after 5 starts not confirmed by Jancar's Android | counter off (`--keep-counter` keeps it; older LKs, such as the JCAC10S08 one, have none) |
| `reboot bootloader` (RTC fastboot flag) ignored | opens fastboot, once; `bootonce-bootloader` in `MISC` too |
| `fastboot flashing unlock` / `lock`: volume key (missing), then `userdata` erased | no key, data kept |
| unlocked: 5 s "Orange State" screen | skipped (`--keep-orange` keeps it) |

## UJC201 (AC8257)

Its LK is already unlocked, already clears the `reboot bootloader` and `reboot recovery` requests by itself, and has no
"Orange State" screen. So the patch changes little: a few instructions in place, no added code.

| Stock LK | Patched LK |
|---|---|
| MetaZone counter `0x101A2`: above 4 starts not confirmed by Jancar's Android, the LK looks for `jac.upd` on the SD card, then on the USB stick, and installs it if found | counter ignored (`--keep-counter` keeps it) |
| `fastboot flashing unlock` / `lock`: volume key, then `userdata` erased | no key, data kept |

- Under LineageOS nothing resets this counter: one start in six is slower, and a stick with `jac.upd` would put
  Jancar's system back by itself.
- Under Jancar's Android this search is a rescue: do not patch, or use `--keep-counter`. An update requested by Android
  (index `0x101F2`) still works.
- **Risk.** The partition also holds a certificate with the hash of the stock LK. A unit with secure boot on would
  refuse the patched LK and not start: the preloader decides (never, only on a locked unit, or always;
  [kaeru wiki](https://github.com/R0rt1z2/kaeru/wiki/Can-I-use-kaeru-on-my-device%3F)), and the
  patched LK has not been tried yet. A good sign: the boot log of one UJC201 says secure boot off (`hw sbc: 0`), unit
  unlocked (`lock_state = 0x3`), and shows no check of the LK. Check yours before writing: `adb root`, then
  `adb shell cat /proc/pl_lk`. With `hw sbc: 1`, do not write the patched LK. Write **LK only**, leave `lk2` as it is, and keep SP Flash Tool and the stock LK
  at hand.

## Use

```
python3 lkpatch.py emmc_user.bin
```

Input: the full eMMC backup (starts at `0x0`, with the GPT: `emmc_user.bin` of tutorial 5), or an LK image
(`lk.bin`, `lk.img`). Output: `lk-librehu.bin`, and `lk-stock.bin` (copy of your stock LK) when the input is a
backup. Python 3, no dependency.

| Option | Effect |
|---|---|
| `-o name.bin` | name of the produced file; refused if it would replace the input (even through a link) or `lk-stock.bin` |
| `--check` | checks that every place is found, writes nothing |
| `--keep-counter` | keeps the boot counter (useful only with Jancar's Android, which resets it) |
| `--keep-orange` | AC8227L: keeps the "Orange State" screen |
| `--logo-wait` | AC8227L, trial: waits for the boot logo and notes the result (see below) |

An `lk-stock.bin` already in the folder is kept if it is the same as the backup's LK; otherwise (another unit, another
backup) nothing is written.

Write: SP Flash Tool, **Download** tab, scatter of your head unit (JCAC10003: [`scatter/`](../../scatter/README.en.md)), untick everything but
**LK**, *Location* = `lk-librehu.bin`, Download, plug the switched-off unit. Way back: the same with `lk-stock.bin`.
**Never Format All or Firmware Upgrade.**

## Lit but black screen, no logo (AC8227L, `--logo-wait`)

On the AC8227L the LK does not show the logo itself: it loads it in memory, raises a flag for ARM2 (the small processor
that runs the display at start) and goes on without waiting for its answer. The kernel then clears the picture at
about 3 s. If ARM2 is late, nothing is seen.

`--logo-wait` waits for that answer, 2 s at most and 0 ms when it is already there, then writes it at the end of
`/proc/cmdline`:

`librehu.logo=<answer>,<ms waited>,<GPIO43>,<layers on>,<address of layer 0>`

| Value | Meaning |
|---|---|
| answer `29a` | ARM2 has started the display |
| answer `1415f` | ARM2 did not answer within 2 s |
| GPIO43 = `0` | reverse gear detected: ARM2 shows the camera instead of the logo |

The exact cause is not proven: this option fixes the "ARM2 is late" case and measures the others.

## How it works

- Each firmware has its own LK: nothing is at a fixed offset. Each place is found by the shape of the code (string
  reference, instruction sequence, function structure) and the addresses are recomputed for the file; if a place is
  missing or found twice, nothing is written. An LK already patched is refused.
- The added code ([`cave.S`](cave.S), Thumb-2, position independent) goes into the unused tail of fastboot's
  partition name table (128 entries of `0x50` bytes, ~29 used, the lookup stops at the first empty name). Its
  addresses (strcmp, partition lookup, eMMC write, RTC functions, boot mode variable) are in a table filled by
  `lkpatch.py`.
- Rebuilding `CAVE` after a change of `cave.S`: see the French README (same commands); `lkpatch.py` and the site's
  `assets/lkpatch.js` must give the same file.
- The code of `--logo-wait` ([`logo.S`](logo.S)) goes after that of `cave.S` and is rebuilt the same way
  (`-e logo_entry`), to be copied into `LOGO`. Both sources give the bytes of the script (`cave.bin` ends with an alignment `nop`, not copied).
- AC8257: load address `0x48000000` instead of `0x81E00000`; the processor is recognised by a string of the LK.
- Background (boot modes, RTC flags, counter, lock): `docs/LK.md` of the
  [AC8227L kernel repository](https://github.com/LibreHU/android_kernel_autochips_ac8227l/blob/main/docs/LK.md).

| Stock LK (SHA-256 of the image) | Firmware | Result |
|---|---|---|
| `24db8e07b8963986…` | V1.1.21R7 | 10 changes found; same places as the hand-patched LK that was tried |
| `6cdeba6360693cfa…` (`lk.img`), `aa19c9e66a743605…` (partition) | V1.1.80R6 | 10 changes found |
| `e1b4300bf101b1e6…` (partition) | JCAC10S08 "CMLPLAY 9010A", 2020 LK | 9 changes found: this LK has no MetaZone counter; added code run in the emulator with its functions |
| `d3396a2d8db1fd07…` (partition) | UJC201, LK of 2026-01-22 | 5 changes found; counter jump checked in the emulator for values 0 to 9 |
| `17f54802396fa487…` (partition) | UJC201, LK of 2024-03-12 | 5 changes found; same check |
