#!/usr/bin/env python3
"""
repack_kernel.py - same boot / recovery image with another kernel. Copy of tools/twrp/repack_kernel.py of the TWRP
branch; the LineageOS CI uses it for boot-bootmenu-stockkernel.img (the build's boot image with the stock kernel).

    tools/ci/repack_kernel.py <boot.img> <kernel> <out.img> [--cmdline-append "<args>"] [--size 16777216]

Header v0 only. Ramdisk, addresses, os_version and the rest of the command line are kept; the kernel section gets the
512-byte MediaTek image header (magic 0x58881688, size, name "KERNEL", 0xff padding) like the stock images when the
given kernel has none; the SHA-1 id is recomputed as AOSP mkbootimg does. Fails if the image does not fit the
partition (RECOVERY: 16 MiB).
"""
import argparse
import hashlib
import struct
import sys

MTK_MAGIC = 0x58881688


def pad(n, p):
    return (n + p - 1) // p * p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('img'); ap.add_argument('kernel'); ap.add_argument('out')
    ap.add_argument('--cmdline-append', default='')
    ap.add_argument('--size', type=int, default=16777216)
    a = ap.parse_args()
    img = open(a.img, 'rb').read()
    if img[:8] != b'ANDROID!':
        sys.exit('not an Android boot image')
    ks, ka, rs, ra, ss, sa, ta, ps, hv = struct.unpack_from('<9I', img, 8)
    if hv != 0 or ss != 0:
        sys.exit('expected header v0 without second stage')
    ro = ps + pad(ks, ps)
    ramdisk = img[ro:ro + rs]
    kernel = open(a.kernel, 'rb').read()
    if struct.unpack_from('<I', kernel, 0)[0] != MTK_MAGIC:
        kernel = struct.pack('<II32s', MTK_MAGIC, len(kernel), b'KERNEL').ljust(512, b'\xff') + kernel
    hdr = bytearray(img[:ps])
    struct.pack_into('<I', hdr, 8, len(kernel))
    if a.cmdline_append:
        cmd = bytes(hdr[64:576]).split(b'\0')[0]
        cmd = (cmd + b' ' + a.cmdline_append.encode()).strip()
        if len(cmd) > 511:
            sys.exit('command line too long')
        hdr[64:576] = cmd.ljust(512, b'\0')
    sha = hashlib.sha1()
    for blob in (kernel, ramdisk, b''):
        sha.update(blob)
        sha.update(struct.pack('<I', len(blob)))
    hdr[576:608] = sha.digest().ljust(32, b'\0')
    out = bytes(hdr) + kernel + b'\0' * (pad(len(kernel), ps) - len(kernel)) + ramdisk + b'\0' * (pad(rs, ps) - rs)
    if len(out) > a.size:
        sys.exit('image of %d bytes, partition of %d' % (len(out), a.size))
    open(a.out, 'wb').write(out)
    print('%s: %d bytes, kernel %d -> %d, cmdline "%s"' % (a.out, len(out), ks, len(kernel),
                                                       bytes(hdr[64:576]).split(b'\0')[0].decode()))


if __name__ == '__main__':
    main()
