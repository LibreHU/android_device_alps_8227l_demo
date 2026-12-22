@ Copyright (C) 2026 LibreHU
@ SPDX-License-Identifier: AGPL-3.0-or-later
@ LibreHU LK patch for Autochips AC8227L stock LK (Thumb-2).
@ Copied into the unused tail of the fastboot partition name table; position independent.
@ Every absolute address is read from the literal table at the end, filled by lkpatch.py.
.syntax unified
.cpu cortex-a7
.thumb
.text

@ Entered by b.w from the BCB check of MISC, right after strcmp(buf, "boot-recovery").
@ r0 = strcmp result. The first instruction is rewritten by lkpatch.py to "mov ip, <buffer register>".
@ Returns to the epilogue of the BCB check with r0 = 1 (mode set) or 0.
.global bcb_entry
.thumb_func
bcb_entry:
    mov     ip, r5
    push    {r4, r5, r6, r7}
    mov     r7, ip                  @ r7 = BCB buffer (first 0x440 bytes of MISC)
    movs    r6, #2                  @ "boot-recovery": recovery mode, as stock
    cbz     r0, 1f
    mov     r0, r7
    adr     r1, bobstr
    ldr     r3, L_strcmp
    blx     r3
    cbnz    r0, 5f
    movs    r6, #0x63               @ "bootonce-bootloader": fastboot mode
1:  movs    r0, #0                  @ one-shot: clear the 32-byte command, keep status and recovery args
    movs    r1, #0
2:  str     r0, [r7, r1]
    adds    r1, #4
    cmp     r1, #32
    blt     2b
    ldr     r0, L_miscstr
    ldr     r3, L_lookup
    blx     r3                      @ partition by name
    cbz     r0, 3f                  @ not found: no write, keep the old behaviour
    ldr     r2, [r0]                @ start sector
    ldr     r0, [r0, #8]            @ part_id
    lsrs    r3, r2, #23             @ u64 offset = sector * 512
    lsls    r2, r2, #9
    sub     sp, sp, #16
    str     r7, [sp]                @ buf
    movs    r1, #0
    str     r1, [sp, #4]
    mov.w   r1, #512
    str     r1, [sp, #8]            @ u64 size = 512
    movs    r1, #0
    str     r1, [sp, #12]
    ldr     r1, L_write             @ emmc_write(part_id, u64 offset, buf, u64 size)
    blx     r1
    add     sp, sp, #16
3:  ldr     r3, L_bootmode
    ldr     r3, [r3]                @ &g_boot_mode
    str     r6, [r3]
    movs    r0, #1
    b       6f
5:  movs    r0, #0
6:  pop     {r4, r5, r6, r7}
    ldr     r3, L_bcbret
    bx      r3

@ Called (bl) instead of the RTC recovery check of boot_mode_select: same result, and the RTC
@ recovery flag is cleared once seen (stock only reads it), so "reboot recovery" is one-shot.
.global rtc_entry
.thumb_func
rtc_entry:
    push    {r4, lr}
    ldr     r3, L_reccheck
    blx     r3
    mov     r4, r0
    cbz     r0, 7f
    movs    r0, #0
    ldr     r3, L_recset
    blx     r3
7:  mov     r0, r4
    pop     {r4, pc}

@ Tail-called (b.w) instead of the rest of boot_mode_select: runs it, then, if the RTC fastboot
@ flag is set (kernel "reboot bootloader", LK "fastboot reboot-bootloader"), clears it and selects
@ fastboot. One-shot. The stock LK sets this flag but never reads it.
.global fast_entry
.thumb_func
fast_entry:
    push    {r4, lr}
    ldr     r3, L_next
    blx     r3
    mov     r4, r0
    sub     sp, sp, #8
    movs    r1, #0
    str     r1, [sp]
    mov     r1, sp
    movw    r0, #0x802c             @ RTC_PDN1
    ldr     r3, L_rtcread
    blx     r3
    ldrh    r1, [sp]
    add     sp, sp, #8
    tst     r1, #0x2000             @ RTC_PDN1 fastboot bit
    beq     8f
    movs    r0, #0
    ldr     r3, L_fastset
    blx     r3                      @ clear it
    ldr     r3, L_bootmode
    ldr     r3, [r3]
    movs    r2, #0x63
    str     r2, [r3]
8:  mov     r0, r4
    pop     {r4, pc}

.balign 4
bobstr:
    .asciz  "bootonce-bootloader"
.balign 4
.global littab
littab:
L_strcmp:   .word 0
L_miscstr:  .word 0
L_lookup:   .word 0
L_write:    .word 0
L_bootmode: .word 0
L_bcbret:   .word 0
L_reccheck: .word 0
L_recset:   .word 0
L_next:     .word 0
L_rtcread:  .word 0
L_fastset:  .word 0
    .hword  0                       @ kept: lkpatch.py embeds these bytes, and the digests of its files are published
.global marker
marker:
    .ascii  "LibreHU-LK-patch-1\0\0"
.global cave_end
cave_end:
