    .syntax unified
    .thumb
    .text
    .global _stub
    .thumb_func
/* r0 = ctx, r1 = tag, r2 = *addr, r3 = *size ; 返回 0 成功 / -1 失败 */
_stub:
    push    {r4, lr}
    ldr     r4, =0x64747265          /* 'dtre' */
    cmp     r1, r4
    beq     dtre_case
    ldr     r4, =0x6B726E6C          /* 'krnl' */
    cmp     r1, r4
    beq     krnl_case
fail_case:
    movs    r4, #0
    str     r4, [r2]
    str     r4, [r3]
    movs    r0, #0
    subs    r0, #1
    pop     {r4, pc}
dtre_case:
    ldr     r4, =0x9FF40000          /* 我们把解密后的 DeviceTree.payload 放这里 */
    str     r4, [r2]
    ldr     r4, =0x0000E980          /* 59776 字节 */
    str     r4, [r3]
    movs    r0, #0
    pop     {r4, pc}
krnl_case:
    ldr     r4, =0x83000000
    str     r4, [r2]
    ldr     r4, =0x005F1D90
    str     r4, [r3]
    movs    r0, #0
    pop     {r4, pc}
    .pool
