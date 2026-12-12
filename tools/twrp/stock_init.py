#!/usr/bin/env python3
"""
Puts the stock V1.1.21R7 recovery start-up into a TWRP recovery image built by the CI:

  /init        prebuilt/recovery_init_v1.1.21r7     (stock recovery /init; /sbin/ueventd links to it)
  /init.rc     recovery/stock-init/init.rc           (stock recovery init.rc, adapted for TWRP)
  /ueventd.rc  prebuilt/recovery_ueventd_v1.1.21r7.rc (stock recovery ueventd.rc)
  /nonplat_*contexts  copies of the TWRP /vendor_*contexts (names the stock 8.1 init looks for)

Why: on an AC8227L unit with its stock 3.18 kernel, the init built with TWRP hangs at coldboot (uevent
regeneration stops at /sys/devices/odm, then the 60 s timeout on /dev/.coldboot_done); the same TWRP with the
stock recovery /init, init.rc and ueventd.rc starts, with ADB and touch (tested on another AC8227L unit,
November 2026). Everything else of the TWRP ramdisk (recovery, libraries, sepolicy, fstab) is kept.

    tools/twrp/stock_init.py <recovery.img> [<out.img>]   (default: rewrite in place)

Header v0 only. Kernel, addresses, command line and os_version are kept; the ramdisk size and the SHA-1 id
are recomputed. The new ramdisk is gzip (the stock kernel only unpacks gzip) with a fixed mtime.
"""
import gzip
import hashlib
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPLACE = {
    "init": os.path.join(ROOT, "prebuilt/recovery_init_v1.1.21r7"),
    "init.rc": os.path.join(ROOT, "recovery/stock-init/init.rc"),
    "ueventd.rc": os.path.join(ROOT, "prebuilt/recovery_ueventd_v1.1.21r7.rc"),
}
MODES = {"init": 0o100750, "init.rc": 0o100750, "ueventd.rc": 0o100644}


def pad(n, p):
    return (n + p - 1) // p * p


def cpio_entries(data):
    """newc entries as [header fields (13 ints), name, file data]."""
    out, i = [], 0
    while True:
        h = data[i:i + 110]
        if h[:6] != b"070701":
            sys.exit("ramdisk is not a newc cpio archive")
        f = [int(h[6 + 8 * k:14 + 8 * k], 16) for k in range(13)]
        namesize, filesize = f[11], f[6]
        name = data[i + 110:i + 110 + namesize - 1].decode()
        j = pad(i + 110 + namesize, 4)
        out.append([f, name, data[j:j + filesize]])
        i = pad(j + filesize, 4)
        if name == "TRAILER!!!":
            return out


def cpio_pack(entries):
    blob = bytearray()
    for f, name, body in entries:
        f = list(f)
        f[6] = len(body)
        f[11] = len(name) + 1
        blob += b"070701" + b"".join(b"%08X" % v for v in f)
        blob += name.encode() + b"\0"
        blob += b"\0" * (pad(len(blob), 4) - len(blob))
        blob += body
        blob += b"\0" * (pad(len(blob), 4) - len(blob))
    blob += b"\0" * (pad(len(blob), 512) - len(blob))
    return bytes(blob)


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) == 3 else src
    img = open(src, "rb").read()
    if img[:8] != b"ANDROID!":
        sys.exit("not an Android boot image")
    ks, ka, rs, ra, ss, sa, ta, ps, hv = struct.unpack_from("<9I", img, 8)
    if hv != 0 or ss != 0:
        sys.exit("expected header v0 without second stage")
    kernel = img[ps:ps + ks]
    ro = ps + pad(ks, ps)
    entries = cpio_entries(gzip.decompress(img[ro:ro + rs]))
    names = [e[1] for e in entries]
    for name, path in REPLACE.items():
        body = open(path, "rb").read()
        if name in names:
            e = entries[names.index(name)]
            e[0][1] = MODES[name]
            e[2] = body
        else:
            f = [300000 + len(entries), MODES[name], 0, 0, 1, 0, len(body), 0, 0, 0, 0, len(name) + 1, 0]
            entries.insert(len(entries) - 1, [f, name, body])
        print("%-11s <- %s (%d bytes, sha256 %s)" % (name, os.path.relpath(path, ROOT), len(body),
                                                     hashlib.sha256(body).hexdigest()[:16]))
    # The stock 8.1 /init reads the Android 8.1 names of the non-platform SELinux files (libselinux of O-MR1:
    # /nonplat_file_contexts and /nonplat_property_contexts next to /plat_*); TWRP 9.0 calls them vendor_*. Without
    # them init stops at 4.8 s ("selinux_android_file_context: Error getting file context handle",
    # "init: panic: rebooting to bootloader": /proc/last_kmsg of the JCAC10003, 12/12/2026), black screen, then a
    # reboot. Each vendor_*contexts file gets a nonplat_* copy.
    names = [e[1] for e in entries]
    for e in list(entries):
        name = e[1]
        if name.startswith("vendor_") and name.endswith("contexts") and "/" not in name:
            twin = "nonplat_" + name[len("vendor_"):]
            body = e[2]
            if twin in names:
                entries[names.index(twin)][2] = body
            else:
                f = [400000 + len(entries), 0o100644, 0, 0, 1, 0, len(body), 0, 0, 0, 0, len(twin) + 1, 0]
                entries.insert(len(entries) - 1, [f, twin, body])
                names = [x[1] for x in entries]
            print("%-25s <- %s (%d bytes)" % (twin, name, len(body)))
    for need in ("nonplat_file_contexts", "nonplat_property_contexts", "plat_file_contexts", "plat_property_contexts"):
        if need not in names:
            sys.exit("missing /%s: the stock 8.1 init would stop at boot" % need)
    link = entries[names.index("sbin/ueventd")][2] if "sbin/ueventd" in names else b""
    if link != b"../init":
        sys.exit("/sbin/ueventd does not link to ../init")
    ramdisk = gzip.compress(cpio_pack(entries), 9, mtime=0)
    sha = hashlib.sha1()
    for blob in (kernel, ramdisk, b""):
        sha.update(blob)
        sha.update(struct.pack("<I", len(blob)))
    hdr = bytearray(img[:ps])
    struct.pack_into("<I", hdr, 16, len(ramdisk))
    hdr[576:608] = sha.digest().ljust(32, b"\0")
    out = bytes(hdr) + kernel + b"\0" * (pad(ks, ps) - ks) + ramdisk + b"\0" * (pad(len(ramdisk), ps) - len(ramdisk))
    open(dst, "wb").write(out)
    print("%s: %d bytes (ramdisk %d -> %d)" % (dst, len(out), rs, len(ramdisk)))


if __name__ == "__main__":
    main()
