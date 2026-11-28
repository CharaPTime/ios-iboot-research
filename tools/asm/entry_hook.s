    .syntax unified
    .thumb
    .text
    .global _entry_hook
    .thumb_func
/* 启动早期把假 blockdev 注册进链表，然后再跳回真正的 main */
_entry_hook:
    push    {r4, lr}
    ldr     r0, =0x81201000       /* 我们的 blockdev */
    ldr     r3, =0x9ff1b32c       /* register_blockdev */
    blx     r3
    pop     {r4, lr}
    ldr     r3, =0x9ff00b51       /* main | thumb */
    bx      r3
    .pool
