    .syntax unified
    .thumb
    .text
    .global _rb
    .thumb_func
/* read_hook(dev, ptr, off_lo, off_hi, len)
 * r0=dev r1=ptr r2=off_lo r3=off_hi, len is the 5th arg (at [sp] on entry)
 */
_rb:
    push    {r4, r5, r6, r7, lr}
    ldr     r4, =0x81000000
    adds    r4, r4, r2
    ldr     r6, [sp, #20]        /* len after 5 pushes */
    movs    r5, #0
1:
    cmp     r5, r6
    bge     2f
    ldrb    r7, [r4, r5]
    strb    r7, [r1, r5]
    adds    r5, r5, #1
    b       1b
2:
    movs    r0, r6               /* return bytes read */
    pop     {r4, r5, r6, r7, pc}

    .global _fail
    .thumb_func
_fail:
    movs    r0, #0
    subs    r0, #1
    bx      lr

    .pool
