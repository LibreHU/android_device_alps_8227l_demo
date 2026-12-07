# SP Flash Tool — JCAC10003 (AC8227L, 2 GB / 64 GB)

*Français : [README.md](README.md)*

| File | Purpose |
|---|---|
| `AC8227L_JCAC10003_64GB_Android_scatter.txt` | stock V1.1.80R6 scatter with `userdata` and `sgpt` sized for a 64 GB eMMC (0xE90000000 bytes), from the GPT read on a 2 GB / 64 GB unit (2026-12-08). The 25 partitions have the same addresses as the stock scatter. |
| `readback_ui_bak.xml` | SP Flash Tool v5 **Readback** tab list: the 28 eMMC areas (preloader, primary GPT, 25 partitions, secondary GPT), one file each. `userdata` (55.4 GiB, personal data) is unticked. |

## Backup (Readback)

1. Close SP Flash Tool.
2. Copy `readback_ui_bak.xml` into the SP Flash Tool folder (next to `flash_tool.exe`), replacing the old one.
3. Start SP Flash Tool again and load the `AC8227L_JCAC10003_64GB_Android_scatter.txt` scatter (Download tab).
4. **Readback** tab: the 28 lines show up. They only hold a file name, no folder: pick the backup folder by
   double-clicking each line, then click **Read Back** and plug in the head unit while it is off (USB).

The files total 2,916 MiB. The areas follow the unit's GPT with no gap or overlap; the table with every offset is in
[README.md](README.md).

**Keep the backup to yourself**: `proinfo.bin`, `nvram.bin`, `protect_f.bin`, `protect_s.bin` hold the serial
number, MAC addresses and calibration of **your** unit. Do not publish them or write them to another unit.

Other eMMC size (16 or 32 GB): only the `userdata` and `sgpt` lines change; take them from the unit's GPT
(`/proc/partitions` or `sgdisk -p`).

## Writing (Download)

Tick a single partition (e.g. `RECOVERY` for TWRP). **Never Format All or Firmware Upgrade**: they erase `NVRAM`,
`PRO_INFO`, the calibration and the GPT.
