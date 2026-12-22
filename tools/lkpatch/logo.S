@ Copyright (C) 2026 LibreHU
@ SPDX-License-Identifier: AGPL-3.0-or-later
@ LibreHU LK patch for Autochips AC8227L stock LK (Thumb-2): optional code of "lkpatch.py --logo-wait" (experimental).
@ Placed after the code of cave.S; position independent. The literal table at the end is filled by lkpatch.py.
@
@ The boot logo is shown by the ARM2 display processor, not by the LK: the LK loads the LOGO partition, sets a flag
@ (ARM2 memory + 0x40c = 0x8227) and goes on; ARM2 enables the layers, writes 0x29a at + 0x408 and lights the panel.
@ The stock LK waits for that answer only before a USB / SD update. This code waits for it on every start, 2 s at most
@ (0 ms when ARM2 has already answered), then reports what it saw at the end of the kernel command line:
@   librehu.logo=<ARM2 answer>,<ms waited>,<GPIO43: 0 = reverse gear>,<display layers on>,<address of layer 0>
.syntax unified
.cpu cortex-a7
.thumb
.text

@ Called (bl) instead of the command line append of "bootprof.lk_t=NNN" in boot_linux.
@ r0 = that string, in a 0xc8-byte buffer of the caller: it is reused for the report.
.global logo_entry
.thumb_func
logo_entry:
    push    {r4, r5, r6, r7, lr}
    sub     sp, sp, #20
    mov     r4, r0
    ldr     r3, L_append
    blx     r3                      @ the stock call
    mov.w   r5, #0x90000000         @ table left by the preloader
    ldr.w   r5, [r5, #0x904]        @ ARM2 memory, the pointer the LK itself uses for the logo flag
    add.w   r5, r5, #0x400          @ block shared with ARM2
    movs    r6, #0                  @ ms waited
1:  mcr     p15, 0, r5, c7, c14, 1  @ clean and invalidate the line, as the stock check does
    dsb
    ldr     r7, [r5, #8]            @ ARM2 answer
    movw    r3, #0x29a
    cmp     r7, r3
    beq     2f
    cmp.w   r6, #2000
    bhs     2f
    movs    r0, #10
    ldr     r3, L_mdelay
    blx     r3
    adds    r6, #10
    b       1b
2:  ldr     r0, L_cmdline           @ no report on a long command line: the stock append stops the boot on overflow
    ldr     r3, L_strlen
    blx     r3
    cmp.w   r0, #0x300
    bhi     4f
    movs    r1, #0
    movs    r2, #0
    movw    r3, #0x29a
    cmp     r7, r3
    bne     3f                      @ display registers are read only once ARM2 has started the display
    movw    r3, #0x7000
    movt    r3, #0x1400             @ OVL
    ldr     r1, [r3, #0x2c]         @ layers on
    ldr     r2, [r3, #0x40]         @ layer 0 address
3:  str     r1, [sp, #8]
    str     r2, [sp, #12]
    movw    r3, #0x5520
    movt    r3, #0x1000             @ GPIO input register of pins 32 to 47
    ldrh    r3, [r3]
    ubfx    r3, r3, #11, #1         @ GPIO43
    str     r3, [sp, #4]
    str     r6, [sp]
    mov     r3, r7
    adr     r2, fmt
    movs    r1, #0xc8
    mov     r0, r4
    ldr     r7, L_snprintf
    blx     r7
    mov     r0, r4
    ldr     r3, L_append
    blx     r3
4:  add     sp, sp, #20
    pop     {r4, r5, r6, r7, pc}

.balign 4
fmt:
    .asciz  "librehu.logo=%x,%d,%d,%x,%x"
.balign 4
.global littab
littab:
L_append:   .word 0
L_mdelay:   .word 0
L_cmdline:  .word 0
L_strlen:   .word 0
L_snprintf: .word 0
.global logo_end
logo_end:
