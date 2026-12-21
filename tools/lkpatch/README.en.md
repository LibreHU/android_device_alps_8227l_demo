# lkpatch — patched LK for Jancar AC8227L units (JCAC10003, JCAC10S08)

*Français : [README.md](README.md)*

Makes a patched copy of **your unit's** LK (bootloader) from your backup. Same tool in the browser, nothing to
install: [librehu.github.io/lk-patch.html](https://librehu.github.io/lk-patch.html) (the file stays on your computer;
same options, same refusals, the same file byte for byte, and its "Details" show the lines of `lkpatch.py`).

> **Experimental.** The produced LK has not started on a unit yet. Checked on three stock LKs (V1.1.21R7 and
> V1.1.80R6 of the JCAC10003, the 2020 LK of the JCAC10S08): same places as the hand-patched LK that works on a
> JCAC10003 (JAC_829C1), and the new code run in an emulator (unicorn) with the LK's real functions. The preloader is never touched: SP Flash Tool can always write the
> stock LK back.

## What it changes

| Stock LK | Patched LK |
|---|---|
| `reboot recovery` sets an RTC flag the LK never clears: recovery at every start, even after a reflash | the flag works once |
| a `boot-recovery` command left in `MISC`: same loop | the command works once (the recovery arguments stay) |
| MetaZone counter `0x101A2`: recovery forced after 5 starts not confirmed by Jancar's Android | counter off (older LKs, such as the JCAC10S08 one, have none) |
| `reboot bootloader` (RTC fastboot flag) ignored | opens fastboot, once; `bootonce-bootloader` in `MISC` too |
| `fastboot flashing unlock` / `lock`: volume key (missing), then `userdata` erased | no key, data kept |
| unlocked: 5 s "Orange State" screen | skipped (`--keep-orange` keeps it) |

## Use

```
python3 lkpatch.py emmc_user.bin
```

Input: the full eMMC backup (starts at `0x0`, with the GPT: `emmc_user.bin` of tutorial 5), or an LK image
(`lk.bin`, `lk.img`). Output: `lk-librehu.bin`, and `lk-stock.bin` (copy of your stock LK) when the input is a
backup. Options: `--keep-orange` keeps the "Orange State" screen, `--check` checks without writing, `-o name.bin`
changes the name of the produced file (refused if it would replace the input or `lk-stock.bin`). An `lk-stock.bin` already in the folder is kept if it is the same as the backup's LK; otherwise (another unit, another backup) nothing is written. Python 3, no
dependency.

Write: SP Flash Tool, **Download** tab, scatter from [`scatter/`](../../scatter/README.en.md), untick everything but
**LK**, *Location* = `lk-librehu.bin`, Download, plug the switched-off unit. Way back: the same with `lk-stock.bin`.
**Never Format All or Firmware Upgrade.**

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
- Background (boot modes, RTC flags, counter, lock): `docs/LK.md` of the
  [AC8227L kernel repository](https://github.com/LibreHU/android_kernel_autochips_ac8227l/blob/main/docs/LK.md).

| Stock LK (SHA-256 of the image) | Firmware | Result |
|---|---|---|
| `24db8e07b8963986…` | V1.1.21R7 | 10 changes found; same places as the hand-patched LK that was tried |
| `6cdeba6360693cfa…` (`lk.img`), `aa19c9e66a743605…` (partition) | V1.1.80R6 | 10 changes found |
| `e1b4300bf101b1e6…` (partition) | JCAC10S08 "CMLPLAY 9010A", 2020 LK | 9 changes found: this LK has no MetaZone counter; added code run in the emulator with its functions |
