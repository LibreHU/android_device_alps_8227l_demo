#!/usr/bin/env python3
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
#
"""Usage: unversion_imports.py <library> <symbol>...

Imports of an Android 8.1 library that a later libc gives under another version name (get_malloc_leak_info@LIBC_PRIVATE
became @LIBC_DEPRECATED in Android 10): the linker then refuses the library. The entry of these imports in
.gnu.version is set to 1 (no version), so that they are looked up by name. No code and no size change; done in place,
nothing is written when an import has no version any more."""
import struct
import sys


def main(path, names):
    with open(path, 'rb') as f:
        b = bytearray(f.read())
    if b[:6] != b'\x7fELF\x01\x01':
        sys.exit(path + ': not a 32-bit little endian ELF file')
    phoff, = struct.unpack_from('<I', b, 28)
    phnum, = struct.unpack_from('<H', b, 44)
    ph = [struct.unpack_from('<8I', b, phoff + 32 * i) for i in range(phnum)]

    def offset(va):
        return next(va - p[2] + p[1] for p in ph if p[0] == 1 and p[2] <= va < p[2] + p[4])

    dyn = next(p for p in ph if p[0] == 2)
    tags = {}
    for i in range(dyn[4] // 8):
        t, v = struct.unpack_from('<2I', b, dyn[1] + 8 * i)
        if t == 0:
            break
        tags.setdefault(t, v)
    strtab, symtab, versym = offset(tags[5]), offset(tags[6]), offset(tags[0x6ffffff0])
    # number of symbols: nchain of DT_HASH, else up to the string table that follows the symbols
    count = struct.unpack_from('<I', b, offset(tags[4]) + 4)[0] if 4 in tags else (strtab - symtab) // 16
    left, changed = set(names), 0
    for i in range(count):
        name, _, _, _, _, shndx = struct.unpack_from('<3I2BH', b, symtab + 16 * i)
        s = b[strtab + name:b.index(0, strtab + name)].decode('latin1')
        if s not in left:
            continue
        if shndx != 0:
            sys.exit(f'{path}: {s} is not an import')
        left.remove(s)
        if struct.unpack_from('<H', b, versym + 2 * i)[0] > 1:
            struct.pack_into('<H', b, versym + 2 * i, 1)
            changed += 1
    if left:
        sys.exit(f'{path}: not found: {" ".join(sorted(left))}')
    if changed:
        with open(path, 'wb') as f:
            f.write(b)
    print(f'{path}: {changed} import(s) without version')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
