    .syntax unified
    .thumb
    .text
    .global _entry_hook
    .thumb_func
/* 关键：bx 到 Thumb 函数时地址最低位必须为 1，否则会切到 ARM 状态执行垃圾 */
_entry_hook:
    push    {r4, lr}
    ldr     r0, =0x81201000
    ldr     r3, =0x9ff1b32d       /* register_blockdev | thumb */
    blx     r3
    pop     {r4, lr}
    ldr     r3, =0x9ff00b51       /* main | thumb */
    bx      r3
    .pool
