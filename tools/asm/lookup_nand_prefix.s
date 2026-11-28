    .syntax unified
    .thumb
    .text
    .global _lk
    .thumb_func
/* trampoline：名字以 "nand_" 开头（nand_firmware / nand_syscfg）就返回我们的设备 */
_lk:
    push    {r4, lr}
    ldr     r1, =0x9FF2BC8C      /* "nand_firmware" 的前 5 字节足够辨识 "nand_" */
    mov     r2, r0
    movs    r3, #5
1:
    ldrb    r4, [r1]
    ldrb    r0, [r2]
    cmp     r4, r0
    bne     2f
    adds    r1, r1, #1
    adds    r2, r2, #1
    subs    r3, r3, #1
    bne     1b
    ldr     r0, =0x81201000      /* 匹配 "nand_" -> 我们的设备 */
    pop     {r4, pc}
2:
    movs    r0, #0
    pop     {r4, pc}
    .pool
