    .syntax unified
    .thumb
    .text
    .global _lk
    .thumb_func
/* trampoline：名字等于 "nand_firmware" 才返回我们的设备，否则返回 NULL */
_lk:
    ldr     r1, =0x9FF2BC8C      /* "nand_firmware" */
    mov     r2, r0
1:
    ldrb    r3, [r1]
    ldrb    r4, [r2]
    cmp     r3, r4
    bne     2f
    cmp     r3, #0
    beq     3f
    adds    r1, r1, #1
    adds    r2, r2, #1
    b       1b
3:
    ldr     r0, =0x9FF3E100
    bx      lr
2:
    movs    r0, #0
    bx      lr

    .pool
