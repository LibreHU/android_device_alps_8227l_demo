#!/usr/bin/env python3
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
"""TWRP zip of a LineageOS build for the Jancar JCAC10003 (AC8227L), installed by tools/flashable/update-binary.sh.

LineageOS's own zip (`mka bacon`, ota_from_target_files.py) is not made for this tree (prebuilt stock kernel, stock
vendor, no recovery built). This one holds:
- system.img as a raw image cut in pieces of --chunk-mib MiB (each under 2 GiB: no zip64, which TWRP's unzip may not
  read), written to ANDROID at their offsets and checked against the SHA-256 of the whole image;
- boot-bootmenu.img: the build's boot image (LibreHU kernel) with the LibreHU boot menu, always (decision of the owner,
  13/12/2026; tools/bootmenu/mkboot.py: bootmenu as /init of the ramdisk; TWRP / Android / Fastboot, Android after 3 s);
- recovery/twrp.img (--twrp DIR, tools/ci/fetch_twrp.py): the latest TWRP of this unit, written to RECOVERY by the zip
  only when it is newer than the TWRP running (getprop ro.librehu.twrp), decision of the owner of 13/12/2026;
- viper/ (--viper DIR, tools/fetch_viper.sh, LineageOS 16.0 and later): the 32-bit ViPERFX_RE driver of the ROM's
  ViPER4Android app, put in /vendor/lib/soundfx by the zip;
- vendor-cleanup/: README.md (why the maker's apps and MediaTek's framework overlay are removed) and restore.sh,
  copied with the backup that update-binary makes before removing them (tools/flashable/vendor-cleanup).

    tools/make_flashable_zip.py <system.img (sparse or raw)> <boot-bootmenu.img> <out.zip>
        [--build NAME] [--lineage-version V] [--twrp DIR] [--viper DIR] [--chunk-mib N]
--lineage-version: ro.lineage.build.version of the system image, written to info/lineage_version: the installer
refuses an update from the LineageOS Updater app when the installed system is another version.
"""
import argparse
import hashlib
import os
import struct
import zipfile

SPARSE_MAGIC = 0xED26FF3A
HERE = os.path.dirname(os.path.abspath(__file__))
VIPER_FILES = ("libv4a_re_armeabi-v7a.so", "LICENSE", "SOURCE", "version", "SHA256SUMS")
CLEANUP_FILES = ("README.md", "restore.sh")


def raw_blocks(path):
    """The raw image's bytes, in pieces: a sparse image (Android sparse format, libsparse) expanded, a raw one read."""
    with open(path, "rb") as f:
        head = f.read(28)
        if len(head) < 28 or struct.unpack_from("<I", head)[0] != SPARSE_MAGIC:
            f.seek(0)
            while True:
                b = f.read(1 << 20)
                if not b:
                    return
                yield b
        _, major, _, file_hdr, chunk_hdr, blk, _, total_chunks, _ = struct.unpack("<IHHHHIIII", head)
        if major != 1:
            raise SystemExit(f"{path}: sparse version {major}")
        f.seek(file_hdr)
        zero = bytes(1 << 20)
        for _ in range(total_chunks):
            ctype, _, csz, _ = struct.unpack("<HHII", f.read(12))
            f.seek(chunk_hdr - 12, 1)
            n = csz * blk
            if ctype == 0xCAC1:  # raw
                while n:
                    b = f.read(min(n, 1 << 20))
                    if not b:
                        raise SystemExit(f"{path}: truncated")
                    n -= len(b)
                    yield b
            elif ctype == 0xCAC2:  # fill
                fill = f.read(4) * (1 << 18)
                while n:
                    k = min(n, len(fill))
                    n -= k
                    yield fill[:k]
            elif ctype == 0xCAC3:  # don't care: zeros in a raw image
                while n:
                    k = min(n, len(zero))
                    n -= k
                    yield zero[:k]
            elif ctype == 0xCAC4:  # crc32
                f.read(4)
            else:
                raise SystemExit(f"{path}: unknown chunk 0x{ctype:x}")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("system")
    ap.add_argument("boot_bootmenu")
    ap.add_argument("out")
    ap.add_argument("--build", default="")
    ap.add_argument("--lineage-version", default="")
    ap.add_argument("--twrp", default="")
    ap.add_argument("--viper", default="")
    ap.add_argument("--chunk-mib", type=int, default=1024)
    a = ap.parse_args()
    chunk = a.chunk_mib << 20
    for p in (a.system, a.boot_bootmenu):
        if not os.path.isfile(p):
            raise SystemExit(f"{p} missing")
    if open(a.boot_bootmenu, "rb").read(8) != b"ANDROID!":
        raise SystemExit(f"{a.boot_bootmenu}: not an Android boot image")
    if a.viper:
        for n in VIPER_FILES:
            if not os.path.isfile(os.path.join(a.viper, n)):
                raise SystemExit(f"{os.path.join(a.viper, n)} missing: run tools/fetch_viper.sh first")
    for n in CLEANUP_FILES:
        if not os.path.isfile(os.path.join(HERE, "flashable", "vendor-cleanup", n)):
            raise SystemExit(f"tools/flashable/vendor-cleanup/{n} missing")

    with zipfile.ZipFile(a.out, "w", zipfile.ZIP_DEFLATED, allowZip64=False) as z:
        def add_bytes(name, data, mode=0o644):
            info = zipfile.ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
            info.external_attr = mode << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, data)

        add_bytes("META-INF/com/google/android/update-binary",
                  open(os.path.join(HERE, "flashable", "update-binary.sh"), "rb").read(), 0o755)
        add_bytes("META-INF/com/google/android/updater-script",
                  b"# LibreHU: the installer is update-binary (tools/flashable/update-binary.sh)\n")

        # system: raw pieces of `chunk` bytes, the hash of the whole image
        whole = hashlib.sha256()
        names, size, out = [], 0, None

        def next_part():
            nonlocal out
            if out:
                out.close()
            part = f"system.img.{len(names):03d}"
            names.append(part)
            info = zipfile.ZipInfo(part, date_time=(2020, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            out = z.open(info, "w", force_zip64=False)

        in_part = 0
        for b in raw_blocks(a.system):
            whole.update(b)
            while b:
                if out is None or in_part == chunk:
                    next_part()
                    in_part = 0
                k = min(len(b), chunk - in_part)
                out.write(b[:k])
                in_part += k
                size += k
                b = b[k:]
        if out:
            out.close()

        sums = []
        for name, src in (("boot-bootmenu.img", a.boot_bootmenu),):
            z.write(src, name)
            sums.append(f"{sha256(src)}  {name}")
        twrp = ""
        if a.twrp:
            img = os.path.join(a.twrp, "twrp.img")
            if os.path.isfile(img):
                z.write(img, "recovery/twrp.img")
                sums.append(f"{sha256(img)}  recovery/twrp.img")
                twrp = open(os.path.join(a.twrp, "twrp.version")).read().strip()
                add_bytes("info/twrp_version", twrp + "\n")
                add_bytes("info/twrp_build", open(os.path.join(a.twrp, "twrp.build")).read().strip() + "\n")
            else:
                print(f"{img} missing: zip without TWRP")
        viper = ""
        if a.viper:
            for n in VIPER_FILES:
                z.write(os.path.join(a.viper, n), f"viper/{n}")
            viper = open(os.path.join(a.viper, "version")).read().strip()
        for n in CLEANUP_FILES:
            z.write(os.path.join(HERE, "flashable", "vendor-cleanup", n), f"vendor-cleanup/{n}")

        add_bytes("info/build", (a.build or "unknown") + "\n")
        if a.lineage_version:
            add_bytes("info/lineage_version", a.lineage_version + "\n")
        add_bytes("info/system.size", f"{size}\n")
        add_bytes("info/system.chunk_mib", f"{a.chunk_mib}\n")
        add_bytes("info/system.chunks", " ".join(names) + "\n")
        add_bytes("info/system.sha256", whole.hexdigest() + "\n")
        add_bytes("info/SHA256SUMS", "\n".join(sums) + "\n")
    print(f"{a.out}: system {size} bytes in {len(names)} pieces, sha256 {whole.hexdigest()}, "
          f"TWRP {twrp or 'none'}, ViPER {viper or 'none'}, {os.path.getsize(a.out)} bytes")


if __name__ == "__main__":
    main()
