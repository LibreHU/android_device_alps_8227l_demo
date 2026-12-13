#!/usr/bin/env python3
"""
mkboot.py - boot.img stock AC8227L (JCAC10003) + menu de demarrage (bootmenu en /init du ramdisk)

  1. noyau, adresses, ligne de commande et os_version : ceux de l'image stock, inchanges ;
  2. ramdisk (gzip + cpio newc, racine Android 8.1 complete) : /init -> /init.stock, /init = bootmenu ;
     bootmenu remet /init.stock a sa place avant de le lancer (Android) ;
  3. sortie : en-tete v0, page 2048, id SHA-1 comme AOSP mkbootimg, completee a la taille de la partition.

L'image stock finit par 256 octets de signature (demarrage verifie MediaTek du LK) : l'image produite ne l'a pas.
Un LK verrouille qui exige la verification la refuse ; l'image stock se reflashe alors telle quelle.

Usage : mkboot.py <boot stock.img> <sortie.img> [--init tools/bootmenu/bootmenu] [--size 16777216]
"""
import argparse, gzip, hashlib, io, os, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def pad(b, page):
    return b + b'\0' * ((page - len(b) % page) % page)


def cpio_parse(data):
    ents, off = [], 0
    while True:
        if data[off:off + 6] != b'070701':
            sys.exit('cpio newc attendu a %d' % off)
        f = [int(data[off + 6 + 8 * i:off + 14 + 8 * i], 16) for i in range(13)]
        nsz, fsz = f[11], f[6]
        name = data[off + 110:off + 110 + nsz - 1].decode()
        off = (off + 110 + nsz + 3) & ~3
        body = data[off:off + fsz]
        off = (off + fsz + 3) & ~3
        if name == 'TRAILER!!!':
            return ents
        ents.append([f, name, body])


def cpio_build(ents):
    out = bytearray()
    for i, (f, name, body) in enumerate(ents + [[[0] * 13, 'TRAILER!!!', b'']]):
        f = list(f)
        f[0] = i + 1 if name != 'TRAILER!!!' else 0   # ino
        f[6] = len(body); f[11] = len(name) + 1; f[12] = 0
        if name == 'TRAILER!!!':
            f[4] = 1                                   # nlink
        out += b'070701' + b''.join(b'%08X' % v for v in f) + name.encode() + b'\0'
        out += b'\0' * ((4 - len(out) % 4) % 4)
        out += body
        out += b'\0' * ((4 - len(out) % 4) % 4)
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('stock'); ap.add_argument('out')
    ap.add_argument('--init', default=os.path.join(HERE, 'bootmenu'))
    ap.add_argument('--size', type=int, default=16777216)
    a = ap.parse_args()

    img = open(a.stock, 'rb').read()
    if img[:8] != b'ANDROID!':
        sys.exit('pas une image boot Android')
    ks, ka, rs, ra, ss, sa, ta, page, hv, osv = struct.unpack_from('<10I', img, 8)
    name = img[48:64]; cmdline = img[64:576].split(b'\0')[0]; extra = img[608:1632]
    kernel = img[page:page + ks]
    roff = page + (ks + page - 1) // page * page
    ramdisk = img[roff:roff + rs]

    ents = cpio_parse(gzip.decompress(ramdisk))
    names = [e[1] for e in ents]
    if 'init.stock' in names:
        sys.exit('ramdisk deja modifie (init.stock present)')
    init = ents[names.index('init')]
    init[1] = 'init.stock'
    bm = open(a.init, 'rb').read()
    f = list(init[0]); f[1] = 0o100750; f[2] = f[3] = 0
    ents.append([f, 'init', bm])
    # gzip.compress(..., mtime=) needs Python 3.8; the ROM CI runs this script in an Ubuntu 18.04 container
    # (Python 3.6): GzipFile takes mtime since 3.1. mtime 0: same ramdisk for the same input.
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode='wb', compresslevel=9, mtime=0) as gz:
        gz.write(cpio_build(ents))
    rd = buf.getvalue()

    sha = hashlib.sha1()
    for blob in (kernel, rd, b''):
        sha.update(blob); sha.update(struct.pack('<I', len(blob)))
    hdr = struct.pack('<8s10I', b'ANDROID!', len(kernel), ka, len(rd), ra, 0, sa, ta, page, hv, osv)
    hdr += name + cmdline.ljust(512, b'\0') + sha.digest().ljust(32, b'\0') + extra
    out = pad(hdr, page) + pad(kernel, page) + pad(rd, page)
    if len(out) > a.size:
        sys.exit('image de %d octets, partition de %d' % (len(out), a.size))
    open(a.out, 'wb').write(out.ljust(a.size, b'\0'))
    print('%s : noyau %d, ramdisk %d -> %d (bootmenu %d), cmdline "%s"' % (
        a.out, len(kernel), rs, len(rd), len(bm), cmdline.decode()))


if __name__ == '__main__':
    main()
