#!/usr/bin/env python3
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
"""LibreHU AC8227L kernel for the LineageOS boot image, in place of the stock V1.1.21R7 kernel (decision of the owner,
13/12/2026: our kernel, branch main).

    tools/ci/fetch_kernel.py <out dir> [--repo LibreHU/android_kernel_autochips_AC8227L] [--tag latest-main]

Downloads zImage-dtb, BUILD_INFO.txt and release.txt of the release <tag> (public download URLs, retried), checks
zImage-dtb against the sha256 that BUILD_INFO.txt lists for it (the moving latest-main tag can be replaced between two
downloads: the three files are fetched again, up to 4 times) and that the kernel is "Linux version 3.18.79+": the
stock vendor modules (/vendor/lib/modules: Wi-Fi, Bluetooth, GPS, FM) only load with vermagic "3.18.79+ SMP preempt
mod_unload modversions ARMv7", which the LibreHU kernel keeps with the stock symbol CRCs (docs/AUDIT.md of the kernel).
Writes <out dir>/kernel (512-byte MediaTek image header "KERNEL" + zImage-dtb, like prebuilt/kernel), version
(version= of release.txt, e.g. r72-bdd84964a), BUILD_INFO.txt and release.txt. Exit 1 when no checked kernel could be
fetched."""
import argparse
import hashlib
import os
import struct
import sys
import time
import urllib.request

MTK_MAGIC = 0x58881688
FILES = ("zImage-dtb", "BUILD_INFO.txt", "release.txt")


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "librehu-ci"})
    with urllib.request.urlopen(req, timeout=180) as r:
        return r.read()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--repo", default="LibreHU/android_kernel_autochips_AC8227L")
    ap.add_argument("--tag", default="latest-main")
    a = ap.parse_args()
    base = f"https://github.com/{a.repo}/releases/download/{a.tag}/"
    for attempt in range(1, 5):
        try:
            data = {n: get(base + n) for n in FILES}
        except Exception as e:  # network: try again
            print(f"attempt {attempt}: {e}")
            time.sleep(attempt * 15)
            continue
        info = data["BUILD_INFO.txt"].decode(errors="replace")
        want = [l.split()[0] for l in info.splitlines() if l.endswith("/zImage-dtb") or l.endswith(" zImage-dtb")]
        got = hashlib.sha256(data["zImage-dtb"]).hexdigest()
        if not want or want[0] != got:
            print(f"attempt {attempt}: zImage-dtb sha256 {got} not the one of BUILD_INFO.txt ({want}): release changing?")
            time.sleep(attempt * 15)
            continue
        first = info.splitlines()[0] if info else ""
        if not first.startswith("Linux version 3.18.79+ "):
            sys.exit(f"not a 3.18.79+ kernel (stock vendor modules would not load): {first!r}")
        k = data["zImage-dtb"]
        if struct.unpack_from("<I", k, 0)[0] != MTK_MAGIC:
            k = struct.pack("<II32s", MTK_MAGIC, len(k), b"KERNEL").ljust(512, b"\xff") + k
        os.makedirs(a.out, exist_ok=True)
        open(os.path.join(a.out, "kernel"), "wb").write(k)
        for n in ("BUILD_INFO.txt", "release.txt"):
            open(os.path.join(a.out, n), "wb").write(data[n])
        ver = ""
        for l in data["release.txt"].decode(errors="replace").splitlines():
            if l.startswith("version="):
                ver = l.split("=", 1)[1].strip()
        open(os.path.join(a.out, "version"), "w").write((ver or "unknown") + "\n")
        print(f"kernel {ver}: {first}")
        print(f"zImage-dtb sha256 {got}, {os.path.join(a.out, 'kernel')} {len(k)} bytes")
        return
    sys.exit(f"no checked kernel from {base}")


if __name__ == "__main__":
    main()
