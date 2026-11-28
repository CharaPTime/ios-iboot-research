    .syntax unified
    .thumb
    .text
    .global _udiv_cave
    .thumb_func
/* __udivdi3 的替换入口：
 *   - 复刻原入口的前三条指令
 *   - 若除数为 0，直接返回 0
 *   - 否则跳回原函数 0xBFF34418 继续
 */
_udiv_cave:
    push    {r4, r5, r6, r7, lr}
    add     r7, sp, #12
    push.w  {r8, r10, r11, lr}

    cmp     r3, #0
    bne     1f
    cmp     r2, #0
    bne     1f

    /* 除数为 0 -> 返回 0 */
    movs    r0, #0
    movs    r1, #0
    pop.w   {r8, r10, r11, lr}
    pop     {r4, r5, r6, r7, pc}

1:
    ldr     r12, =0xBFF34418
    bx      r12

    .pool
