#!/usr/bin/env python3
#
# Copyright (C) 2026 LibreHU
# SPDX-License-Identifier: AGPL-3.0-or-later
"""LibreHU LK patcher for Autochips AC8227L head units (Jancar JCAC10003, JCAC10S08 and similar).

Patches the stock MediaTek LK bootloader so that:
  - "adb reboot bootloader" opens fastboot (one-shot),
  - "adb reboot recovery" and the "boot-recovery" command in MISC are one-shot (no recovery loop),
  - the MetaZone boot counter no longer forces recovery after 5 boots (older LKs, such as the
    JCAC10S08 one of 2020, have no counter: nothing to turn off there),
  - "fastboot flashing unlock" / "fastboot flashing lock" work without the volume keys and
    without erasing userdata,
  - the 5 s "Orange State" screen is skipped (--keep-orange keeps it).

Every patch site is found by its code shape (strings, byte patterns, function structure), not by a
fixed offset, and all addresses are recomputed for the given file. If one site is missing or found
twice, nothing is written. The input file is never modified.

Usage: python3 lkpatch.py <lk.bin | emmc_user_no_userdata.bin> [-o lk-librehu.bin] [--keep-orange] [--check]
"""
import argparse
import hashlib
import os
import struct
import sys

BASE = 0x81E00000          # LK load address (checked through the partition name table pointer)
HDR = 0x200                # MediaTek image header size
MAGIC = 0x58881688
MARKER = b'LibreHU-LK-patch-'

# Code added to the LK (cave.S next to this file, assembled with arm-none-eabi-as, Thumb-2).
CAVE = bytes.fromhex(
    'ac46f0b46746022628b1384626a12b4b9847f8b9632600200021785004312029fbdb2748274b984778b10268'
    '8068d30d520284b00097002101914ff400710291002103912049884704b0204b1b681e60012000e00020f0bc'
    '1d4b184710b51d4b9847044610b100201b4b9847204610bd10b51a4b9847044682b000210091694648f22c00'
    '164b9847bdf8001002b011f4005f06d00020134b98470c4b1b6863221a60204610bd00bf626f6f746f6e6365'
    '2d626f6f746c6f61646572000000000000000000000000000000000000000000000000000000000000000000'
    '00000000000000000000000000004c6962726548552d4c4b2d70617463682d310000')
CAVE_BCB, CAVE_RTC, CAVE_FAST = 0x00, 0x5C, 0x70
LITERALS = ['strcmp', 'miscstr', 'lookup', 'write', 'bootmode', 'bcbret',
            'reccheck', 'recset', 'next', 'rtcread', 'fastset']
LIT_BASE = 0xBC
CAVE_ENTRY_INDEX = 90      # cave goes at this entry of the 128-entry partition name table


class PatchError(Exception):
    pass


def sext(v, bits):
    return v - (1 << bits) if v & (1 << (bits - 1)) else v


class LK:
    def __init__(self, data):
        if len(data) < HDR + 0x1000:
            raise PatchError('file too small for an LK image')
        magic, size = struct.unpack_from('<II', data, 0)
        name = data[8:40].split(b'\0')[0]
        if magic != MAGIC or name != b'lk':
            raise PatchError('not a MediaTek LK image (header magic 0x58881688, name "lk" expected)')
        if HDR + size > len(data):
            raise PatchError('LK header size is larger than the file')
        self.data = bytearray(data)
        self.size = size
        self.img = memoryview(self.data)[HDR:HDR + size]
        self.end = BASE + size
        self.edits = []            # (va, old, new, description)

    # --- raw access -------------------------------------------------------------------------
    def off(self, va):
        if not BASE <= va < self.end:
            raise PatchError(f'address {va:#x} outside the image')
        return va - BASE

    def u16(self, va):
        return struct.unpack_from('<H', self.img, self.off(va))[0]

    def u32(self, va):
        return struct.unpack_from('<I', self.img, self.off(va))[0]

    def bytes_at(self, va, n):
        o = self.off(va)
        return bytes(self.img[o:o + n])

    def find_all(self, pattern, start=None, end=None):
        """pattern: hex string with '??' wildcards; returns matching addresses"""
        toks = pattern.split()
        fixed = [(i, int(t, 16)) for i, t in enumerate(toks) if t != '??']
        n = len(toks)
        lo = self.off(start) if start else 0
        hi = (self.off(end) if end else len(self.img)) - n
        first_i, first_b = fixed[0]
        img = self.img
        out = []
        o = bytes(img).find(bytes([first_b]), lo + first_i)
        raw = bytes(img)
        while o != -1 and o - first_i <= hi:
            s = o - first_i
            if s >= lo and all(raw[s + i] == b for i, b in fixed):
                out.append(BASE + s)
            o = raw.find(bytes([first_b]), o + 1)
        return out

    def find_one(self, pattern, what, start=None, end=None):
        hits = self.find_all(pattern, start, end)
        if len(hits) != 1:
            raise PatchError(f'{what}: expected 1 match, found {len(hits)}')
        return hits[0]

    # --- Thumb-2 decoding / encoding --------------------------------------------------------
    def is_bl(self, va):
        h1, h2 = self.u16(va), self.u16(va + 2)
        return (h1 & 0xF800) == 0xF000 and (h2 & 0xD000) == 0xD000

    def is_bw(self, va):
        h1, h2 = self.u16(va), self.u16(va + 2)
        return (h1 & 0xF800) == 0xF000 and (h2 & 0xD000) == 0x9000

    def t32_target(self, va):
        h1, h2 = self.u16(va), self.u16(va + 2)
        s = (h1 >> 10) & 1
        j1, j2 = (h2 >> 13) & 1, (h2 >> 11) & 1
        i1, i2 = 1 - (j1 ^ s), 1 - (j2 ^ s)
        imm = (s << 24) | (i1 << 23) | (i2 << 22) | ((h1 & 0x3FF) << 12) | ((h2 & 0x7FF) << 1)
        return va + 4 + sext(imm, 25)

    def bl_target(self, va):
        if not self.is_bl(va):
            raise PatchError(f'no BL at {va:#x}')
        return self.t32_target(va)

    @staticmethod
    def enc_t32(va, target, link):
        off = target - (va + 4)
        if off & 1 or not -(1 << 24) <= off < (1 << 24):
            raise PatchError(f'branch {va:#x} -> {target:#x} out of range')
        imm = off & 0x1FFFFFF
        s = (imm >> 24) & 1
        i1, i2 = (imm >> 23) & 1, (imm >> 22) & 1
        j1, j2 = 1 - (i1 ^ s), 1 - (i2 ^ s)
        h1 = 0xF000 | (s << 10) | ((imm >> 12) & 0x3FF)
        h2 = (0xD000 if link else 0x9000) | (j1 << 13) | (j2 << 11) | ((imm >> 1) & 0x7FF)
        return struct.pack('<HH', h1, h2)

    def b16_target(self, va):
        h = self.u16(va)
        if (h & 0xF800) == 0xE000:                       # B T2
            return va + 4 + sext((h & 0x7FF) << 1, 12)
        if (h & 0xF000) == 0xD000 and (h >> 8) & 0xF < 0xE:  # B<cond> T1
            return va + 4 + sext((h & 0xFF) << 1, 9)
        return None

    @staticmethod
    def enc_b16(va, h, target):
        off = target - (va + 4)
        if (h & 0xF800) == 0xE000:
            if off & 1 or not -2048 <= off < 2048:
                raise PatchError('short branch out of range')
            return struct.pack('<H', 0xE000 | ((off >> 1) & 0x7FF))
        if off & 1 or not -256 <= off < 256:
            raise PatchError('conditional branch out of range')
        return struct.pack('<H', (h & 0xFF00) | ((off >> 1) & 0xFF))

    def func_end(self, va, limit=0x400):
        """next push {..., lr} after va (start of the following function)"""
        for a in range(va + 2, va + limit, 2):
            h = self.u16(a)
            if (h & 0xFF00) == 0xB500 or (h == 0xE92D and self.u16(a + 2) & 0x4000):
                return a
        return va + limit

    def func_start(self, va, limit=0x400):
        """nearest preceding push {..., lr} (16-bit or push.w)"""
        a = va
        while a > va - limit:
            a -= 2
            h = self.u16(a)
            if (h & 0xFF00) == 0xB500:
                return a
            if h == 0xE92D and self.u16(a + 2) & 0x4000:
                return a
        raise PatchError(f'function start not found before {va:#x}')

    # --- strings and references -------------------------------------------------------------
    def string_va(self, s, exact=True):
        """address of the string s (NUL-terminated if exact; never the tail of a longer string)"""
        raw = bytes(self.img)
        needle = s + b'\0' if exact else s
        out = []
        o = raw.find(needle)
        while o != -1:
            if o == 0 or raw[o - 1] == 0:
                out.append(BASE + o)
            o = raw.find(needle, o + 1)
        if len(out) != 1:
            raise PatchError(f'string {s!r}: expected 1, found {len(out)}')
        return out[0]

    def pc_refs(self, target):
        """'ldr rX, [pc, #imm]' ... 'add rX, pc' pairs that build address target; returns [(ldr, add)]"""
        out = []
        raw = bytes(self.img)
        for o in range(0, len(raw) - 1, 2):
            h = raw[o] | raw[o + 1] << 8
            if (h & 0xFF78) != 0x4478:           # add rdn, pc (rdn r0-r7)
                continue
            rd = h & 7
            add = BASE + o
            for k in range(1, 13):
                a = add - 2 * k
                if a < BASE:
                    break
                g = self.u16(a)
                if (g & 0xF800) == 0x4800 and (g >> 8) & 7 == rd:
                    lit = ((a + 4) & ~3) + (g & 0xFF) * 4
                    if lit + 4 <= self.end and (self.u32(lit) + add + 4) & 0xFFFFFFFF == target:
                        out.append((a, add))
                    break
        return out

    def ref_one(self, s, what):
        refs = self.pc_refs(self.string_va(s))
        if len(refs) != 1:
            raise PatchError(f'{what}: expected 1 reference to {s!r}, found {len(refs)}')
        return refs[0]

    def pc_pairs(self, start, end):
        """[(ldr, add, value)] for the 'ldr rX, [pc]' / 'add rX, pc' pairs whose add is in [start, end)"""
        out = []
        for add in range(start, end, 2):
            h = self.u16(add)
            if (h & 0xFF78) != 0x4478:
                continue
            for k in range(1, 13):
                a = add - 2 * k
                g = self.u16(a)
                if (g & 0xF800) == 0x4800 and (g >> 8) & 7 == h & 7:
                    out.append((a, add, self.pc_value(a, add)))
                    break
        return out

    def cstr_is(self, va, s):
        return BASE <= va and va + len(s) + 1 <= self.end and self.bytes_at(va, len(s) + 1) == s + b'\0'

    def pc_value(self, ldr, add):
        """value built by the pair 'ldr rX, [pc, #imm]' / 'add rX, pc'"""
        g = self.u16(ldr)
        lit = ((ldr + 4) & ~3) + (g & 0xFF) * 4
        return (self.u32(lit) + add + 4) & 0xFFFFFFFF

    # --- edits ------------------------------------------------------------------------------
    def edit(self, va, new, desc):
        old = self.bytes_at(va, len(new))
        for a, o, n, _d in self.edits:
            if a < va + len(new) and va < a + len(n):
                raise PatchError(f'overlapping edits at {va:#x}')
        self.edits.append((va, old, bytes(new), desc))

    def apply(self):
        for va, old, new, _d in self.edits:
            o = HDR + self.off(va)
            self.data[o:o + len(new)] = new


# ------------------------------------------------------------------------------------------
# Patch sites
# ------------------------------------------------------------------------------------------
def key_loop(lk, label, what):
    """unlock / lock confirmation: the jump into the volume-key wait loop is retargeted to the
    'Start ... flow' block. Returns the address of that block."""
    ldr, _add = lk.ref_one(label, what)
    cands = []
    for a in range(ldr - 2, ldr - 0x40, -2):
        if (lk.u16(a) & 0xF800) == 0xE000:
            t = lk.b16_target(a)
            if a < t < ldr:
                cands.append(a)
    if len(cands) != 1:
        raise PatchError(f'{what}: key wait loop not found ({len(cands)} candidates)')
    b = cands[0]
    loop = lk.b16_target(b)
    if not any(lk.is_bl(x) for x in range(loop, ldr - 2, 2)):
        raise PatchError(f'{what}: no key read call in the wait loop')
    lk.edit(b, lk.enc_b16(b, lk.u16(b), ldr), f'{what}: confirm without volume keys')
    return ldr


def no_erase(lk, flow, what):
    """the 'userdata' erase call of the unlock / lock flow becomes 'movs r0, #0; nop' (success)"""
    refs = [r for r in lk.pc_pairs(flow, lk.func_end(flow)) if lk.cstr_is(r[2], b'userdata')]
    calls = [add + 2 for _ldr, add, _v in refs if lk.is_bl(add + 2)]
    if len(calls) != 1:
        raise PatchError(f'{what}: userdata erase call not found ({len(calls)} candidates)')
    lk.edit(calls[0], bytes.fromhex('0020 00bf'), f'{what}: keep userdata')
    return lk.bl_target(calls[0])


def orange(lk):
    ldr, _add = lk.ref_one(b'Orange State\n\n', 'orange state screen')
    screen = lk.func_start(ldr)
    bws = [a for a in lk.find_all('bd e8 08 40 ?? ?? ?? ??') if lk.is_bw(a + 4) and lk.t32_target(a + 4) == screen]
    if len(bws) != 1:
        raise PatchError(f'orange state screen: caller not found ({len(bws)})')
    pop = bws[0]
    if lk.bytes_at(pop - 4, 4) != bytes.fromhex('0020 08bd'):
        raise PatchError('orange state screen: no "return 0" before the call')
    beqs = [a for a in range(pop - 2, pop - 0x24, -2)
            if (lk.u16(a) & 0xFF00) == 0xD000 and lk.b16_target(a) == pop]
    if len(beqs) != 1:
        raise PatchError('orange state screen: state test not found')
    lk.edit(beqs[0], lk.enc_b16(beqs[0], lk.u16(beqs[0]), pop - 4), 'skip the 5 s Orange State screen')


def boot_mode_select(lk):
    refs = lk.pc_refs(lk.string_va(b'close Check RTC to know if system want to reboot to Fastboot', exact=False))
    if len(refs) != 1:
        raise PatchError(f'boot mode selection: expected 1 reference, found {len(refs)}')
    add = refs[0][1]
    head = '?? ?? ?? ?? ?? ?? ?? ?? ?? b1 ?? 4b 02 22 7b 44 1b 68 1a 60 08 bd 08 bd '
    # V1.1.21R7 / V1.1.80R6: the MetaZone boot counter (INTO_RECOVERY_COUNT) can still send to recovery.
    # Older LKs (JCAC10S08 "CMLPLAY 9010A", 2020) have no counter: the RTC check is followed by the tail.
    with_counter = lk.find_all(head + '?? ?? ?? ?? 00 28 ?? d1 bd e8 08 40 ?? ?? ?? ??', add, add + 0x60)
    without = lk.find_all(head + 'bd e8 08 40 ?? ?? ?? ??', add, add + 0x60)
    if len(with_counter) + len(without) != 1:
        raise PatchError(f'boot mode selection tail: expected 1 match, found {len(with_counter) + len(without)}')
    if with_counter:
        p = with_counter[0]
        rtc, counter, tail = p + 4, p + 0x18, p + 0x24
    else:
        p = without[0]
        rtc, counter, tail = p + 4, None, p + 0x1C
    if not (lk.is_bl(p) and lk.is_bl(rtc) and (counter is None or lk.is_bl(counter)) and lk.is_bw(tail)):
        raise PatchError('boot mode selection: unexpected instructions')
    got = lk.pc_value(p + 10, p + 14)
    return {'rtc_call': rtc, 'reccheck': lk.bl_target(rtc), 'counter_call': counter,
            'tail': tail, 'next': lk.t32_target(tail), 'bootmode_got': got}


def bcb_check(lk):
    _ldr, add = lk.ref_one(b'boot-recovery', 'MISC command check')
    if (lk.u16(add - 4) & 0xF800) != 0x4800:
        raise PatchError('MISC command check: unexpected code')
    mov = lk.u16(add - 2)                      # mov r0, <buffer>
    if (mov & 0xFF87) != 0x4600:
        raise PatchError('MISC command check: buffer register not found')
    bufreg = (mov >> 3) & 0xF
    strcmp = add + 2
    det = add + 6
    h = lk.u16(det)
    if not lk.is_bl(strcmp) or (h & 0xFD00) != 0xB900 or h & 7 != 0:   # cbnz r0, ...
        raise PatchError('MISC command check: strcmp / cbnz not found')
    if lk.bytes_at(det + 4, 4) != bytes.fromhex('0222 0120') or lk.bytes_at(det + 10, 4) != bytes.fromhex('1b68 1a60'):
        raise PatchError('MISC command check: recovery mode store not found')
    if lk.u16(det + 8) != 0x447B:
        raise PatchError('MISC command check: boot mode pointer not found')
    got = lk.pc_value(det + 2, det + 8)
    ret = det + 14
    t = lk.b16_target(ret)
    if t is not None and (lk.u16(ret) & 0xF800) == 0xE000:
        ret = t
    return {'detour': det, 'bufreg': bufreg, 'strcmp': lk.bl_target(strcmp), 'bootmode_got': got, 'bcbret': ret}


def misc_io(lk):
    refs = lk.pc_refs(lk.string_va(b'[mboot_recovery_load_misc]: misc_addr is', exact=False))
    if len(refs) != 1:
        raise PatchError(f'MISC loader: expected 1 reference, found {len(refs)}')
    add = refs[0][1]
    refs = [r for r in lk.pc_pairs(add + 2, add + 0x20) if lk.cstr_is(r[2], b'MISC')]
    if len(refs) != 1 or not lk.is_bw(refs[0][1] + 2):
        raise PatchError('MISC loader: partition name / load call not found')
    load = lk.t32_target(refs[0][1] + 2)
    calls = [a for a in range(load, load + 0x20, 2) if lk.is_bl(a)]
    if len(calls) < 2 or lk.u16(calls[1] - 2) != 0x4620:       # mov r0, r4 ; bl lookup
        raise PatchError('MISC loader: device / partition lookup not found')
    devget, lookup = lk.bl_target(calls[0]), lk.bl_target(calls[1])
    w = lk.find_one('f0 b5 83 b0 0a 9c 05 46 16 46 1f 46 ?? ?? ?? ?? 01 95 32 46 00 94 3b 46 08 99 44 69 a0 47 '
                    'c1 17 03 b0 f0 bd', 'eMMC write helper')
    if lk.bl_target(w + 12) != devget:
        raise PatchError('eMMC write helper: wrong block device')
    return {'miscstr': refs[0][2], 'lookup': lookup, 'write': w}


def rtc_funcs(lk, reccheck):
    def setter(bit, what):
        hits = lk.find_all(f'48 f2 2c 00 ?? ?? ?? ?? bd f8 ?? 10 01 ?? 08 bf {bit} 04 d0')
        hits = [h for h in hits if lk.is_bl(h + 4)]
        if len(hits) != 1:
            raise PatchError(f'{what}: expected 1, found {len(hits)}')
        return lk.func_start(hits[0], 0x30), lk.bl_target(hits[0] + 4)
    recset, rd1 = setter('41 f0 10 01', 'RTC recovery flag setter')
    fastset, rd2 = setter('41 f4 00 51', 'RTC fastboot flag setter')
    p = lk.find_one('48 f2 2c 00', 'RTC recovery flag check', reccheck, reccheck + 0x20)
    calls = [a for a in range(p + 4, p + 0x14, 2) if lk.is_bl(a)]
    if not calls or not rd1 == rd2 == lk.bl_target(calls[0]):
        raise PatchError('RTC read function mismatch')
    if not lk.find_all('00 f0 30 00 a0 f1 10 00', reccheck, reccheck + 0x40):
        raise PatchError('RTC recovery flag check: unexpected code')
    return {'recset': recset, 'fastset': fastset, 'rtcread': rd1}


def cave_place(lk):
    """unused tail of the fastboot partition name table (128 entries of 0x50 bytes, names end at
    the first empty entry); the table address is checked through its pointer in the GOT"""
    raw = bytes(lk.img)
    found = []
    o = raw.find(b'preloader\0')
    while o != -1:
        n = 0
        while n < 128 and o + n * 0x50 < len(raw) and raw[o + n * 0x50] != 0:
            n += 1
        end = o + 128 * 0x50
        if 20 <= n < CAVE_ENTRY_INDEX - 8 and end <= len(raw) and not any(raw[o + n * 0x50:end]):
            if struct.pack('<I', BASE + o) in raw:
                found.append((o, n))
        o = raw.find(b'preloader\0', o + 1)
    if len(found) != 1:
        raise PatchError(f'partition name table: expected 1, found {len(found)}')
    o, n = found[0]
    lo, hi = BASE + o + n * 0x50, BASE + o + 128 * 0x50
    for k in range(0, len(raw) - 3, 2):
        if lo <= struct.unpack_from('<I', raw, k)[0] < hi:
            raise PatchError('partition name table: its free tail is referenced')
    cave = BASE + o + CAVE_ENTRY_INDEX * 0x50
    cave = (cave + 15) & ~15
    if cave + len(CAVE) > hi:
        raise PatchError('partition name table: no room for the added code')
    return cave, n


def patch(lk, keep_orange=False):
    if MARKER in bytes(lk.img):
        raise PatchError('this LK is already patched by lkpatch.py (use the stock LK from your backup)')
    info = {}
    unlock = key_loop(lk, b'Start unlock flow\n', 'unlock')
    lock = key_loop(lk, b'Start lock flow\n', 'lock')
    e1 = no_erase(lk, unlock, 'unlock')
    e2 = no_erase(lk, lock, 'lock')
    if e1 != e2:
        raise PatchError('unlock and lock erase different functions')
    if not keep_orange:
        orange(lk)
    bms = boot_mode_select(lk)
    bcb = bcb_check(lk)
    if bms['bootmode_got'] != bcb['bootmode_got']:
        raise PatchError('two different boot mode variables')
    io = misc_io(lk)
    rtc = rtc_funcs(lk, bms['reccheck'])
    cave, used = cave_place(lk)
    info.update(bms, **bcb, **io, **rtc, cave=cave, table_entries=used)

    # added code
    code = bytearray(CAVE)
    struct.pack_into('<H', code, CAVE_BCB, 0x4684 | (bcb['bufreg'] << 3))   # mov ip, <buffer register>
    lits = {'strcmp': bcb['strcmp'] | 1, 'miscstr': io['miscstr'], 'lookup': io['lookup'] | 1,
            'write': io['write'] | 1, 'bootmode': bcb['bootmode_got'], 'bcbret': bcb['bcbret'] | 1,
            'reccheck': bms['reccheck'] | 1, 'recset': rtc['recset'] | 1, 'next': bms['next'] | 1,
            'rtcread': rtc['rtcread'] | 1, 'fastset': rtc['fastset'] | 1}
    for i, k in enumerate(LITERALS):
        struct.pack_into('<I', code, LIT_BASE + 4 * i, lits[k])
    lk.edit(cave, code, 'added code (one-shot MISC command, RTC flags, fastboot)')
    lk.edit(bcb['detour'], lk.enc_t32(bcb['detour'], cave + CAVE_BCB, False),
            'MISC: "bootonce-bootloader" opens fastboot, command cleared once read')
    lk.edit(bms['rtc_call'], lk.enc_t32(bms['rtc_call'], cave + CAVE_RTC, True),
            '"reboot recovery" flag cleared once read')
    if bms['counter_call'] is not None:
        lk.edit(bms['counter_call'], bytes.fromhex('0020 00bf'), 'MetaZone boot counter off')
    lk.edit(bms['tail'], lk.enc_t32(bms['tail'], cave + CAVE_FAST, False),
            '"reboot bootloader" opens fastboot (once)')
    return info


def read_input(path):
    """LK partition / lk.img, or a full eMMC backup starting at 0x0 (GPT): returns (lk bytes, note)"""
    with open(path, 'rb') as f:
        head = f.read(0x4400)
        if len(head) >= 8 and struct.unpack_from('<I', head, 0)[0] == MAGIC:
            f.seek(0)
            return f.read(), 'LK image'
        if head[0x200:0x208] != b'EFI PART':
            raise PatchError('neither an LK image nor an eMMC backup starting at 0x0 (no GPT found)')
        if len(head) < 0x258:
            raise PatchError('backup file is shorter than its GPT header')
        ent_lba, n_ent, ent_size = struct.unpack_from('<QII', head, 0x248)
        if n_ent * ent_size > 0x100000 or ent_size < 0x80:
            raise PatchError('GPT partition table size is not plausible')
        f.seek(ent_lba * 512)
        table = f.read(n_ent * ent_size)
        for i in range(n_ent):
            e = table[i * ent_size:(i + 1) * ent_size]
            name = e[0x38:0x80].decode('utf-16-le', 'replace').split('\0')[0]
            if name.upper() == 'LK':
                first, last = struct.unpack_from('<QQ', e, 0x20)
                size = (last - first + 1) * 512
                if not 0x1000 <= size <= 0x800000:
                    raise PatchError(f'LK partition size {size:#x} is not plausible')
                f.seek(first * 512)
                data = f.read(size)
                if len(data) != size:
                    raise PatchError('backup file is shorter than the LK partition')
                return data, f'LK partition of the eMMC backup (offset {first * 512:#x}, size {size:#x})'
        raise PatchError('no LK partition in the GPT of this backup')


def main():
    ap = argparse.ArgumentParser(description='Patch a stock AC8227L LK (see the header of this file).')
    ap.add_argument('input', help='LK partition backup (lk.bin), lk.img, or the full eMMC backup '
                                  '(emmc_user_no_userdata.bin, starts at 0x0)')
    ap.add_argument('-o', '--output', help='output file (default: lk-librehu.bin next to the input)')
    ap.add_argument('--keep-orange', action='store_true', help='keep the 5 s "Orange State" screen')
    ap.add_argument('--check', action='store_true', help='only check that every patch site is found')
    a = ap.parse_args()
    try:
        data, kind = read_input(a.input)
        print(f'input   {a.input}: {kind}')
        print(f'        stock LK sha256 {hashlib.sha256(data).hexdigest()}')
        lk = LK(data)
        info = patch(lk, a.keep_orange)
    except (PatchError, OSError) as e:
        print(f'ERROR: {e}\nNothing written. Keep your stock LK. If this LK was already modified (by hand or '
              f'another tool), start again from the stock LK of your backup.')
        return 1
    print(f'LK image size {lk.size:#x}, added code at {info["cave"]:#x}')
    for va, old, new, desc in sorted(lk.edits):
        shown = new.hex() if len(new) <= 8 else f'{len(new)} bytes'
        print(f'  {va:#010x} (file {HDR + va - BASE:#07x})  {desc}  [{shown}]')
    if a.check:
        print('check OK: every patch site found once. Nothing written (--check).')
        return 0
    lk.apply()
    folder = os.path.dirname(os.path.abspath(a.input))
    out = a.output or os.path.join(folder, 'lk-librehu.bin')
    if os.path.abspath(out) == os.path.abspath(a.input):
        print('ERROR: output would overwrite the input')
        return 1
    if kind != 'LK image':
        stock = os.path.join(os.path.dirname(os.path.abspath(out)), 'lk-stock.bin')
        if os.path.abspath(out) == stock:
            print('ERROR: output would overwrite the stock copy lk-stock.bin (the way back): choose another name')
            return 1
        if os.path.exists(stock):
            # an lk-stock.bin left by another backup (another unit) must never pass for this one's way back
            with open(stock, 'rb') as f:
                same = f.read() == data
            if not same:
                print(f'ERROR: {stock} is already there and is not the stock LK of this backup (another unit or '
                      f'another backup?). Nothing written. Move that file away, or write to another folder with -o.')
                return 1
            print(f'stock   {stock}  (already there, same as the stock LK of this backup: kept)')
        else:
            with open(stock, 'wb') as f:
                f.write(data)
            print(f'stock   {stock}  (copy of your stock LK, the way back)')
    with open(out, 'wb') as f:
        f.write(lk.data)
    print(f'output  {out}  sha256 {hashlib.sha256(lk.data).hexdigest()}')
    print('Flash: SP Flash Tool, Download tab, LK row only. Way back: same with your stock LK.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
