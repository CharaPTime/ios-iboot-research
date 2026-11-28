    .syntax unified
    .thumb
    .text
    .global _lk
    .thumb_func
/* trampoline：只对 "nand_firmware" 返回假设备，否则 NULL
 * 注意保存 r4（callee-saved），之前漏了它导致调用者寄存器被破坏
 */
_lk:
    push    {r4, lr}
    ldr     r1, =0x9FF2BC8C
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
    pop     {r4, pc}
2:
    movs    r0, #0
    pop     {r4, pc}

    .pool
