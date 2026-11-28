    .syntax unified
    .thumb
    .text
    .global _rb
    .thumb_func
/* read_block_hook(dev, ptr, block, count): r0=dev r1=ptr r2=block r3=count */
_rb:
    push    {r4, r5, r6, r7, lr}
    ldr     r4, =0x81000000
    lsls    r5, r2, #12
    adds    r4, r4, r5
    lsls    r6, r3, #12
    movs    r7, #0
1:
    cmp     r7, r6
    bge     2f
    ldrb    r5, [r4, r7]
    strb    r5, [r1, r7]
    adds    r7, r7, #1
    b       1b
2:
    movs    r0, #0
    pop     {r4, r5, r6, r7, pc}

    .global _rb_bytes
    .thumb_func
/* read_hook(dev, ptr, off_lo, off_hi, len): 简化成 32 位偏移 */
_rb_bytes:
    push    {r4, r5, r6, r7, lr}
    ldr     r4, =0x81000000
    adds    r4, r4, r2
    movs    r6, r3
    movs    r7, #0
1:
    cmp     r7, r6
    bge     2f
    ldrb    r5, [r4, r7]
    strb    r5, [r1, r7]
    adds    r7, r7, #1
    b       1b
2:
    movs    r0, #0
    pop     {r4, r5, r6, r7, pc}

    .global _fail
    .thumb_func
_fail:
    movs    r0, #0
    subs    r0, #1
    bx      lr

    .pool
