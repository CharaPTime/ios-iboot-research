    .syntax unified
    .thumb
    .text
    .global _entry_hook
    .thumb_func
/* 启动早期注册假 blockdev，然后跳回真正的 main
 * 调用约定改用 iBoot 自己的写法：mov lr, pc ; bx r3
 */
_entry_hook:
    push    {r4, lr}
    ldr     r0, =0x81201000       /* 我们的 blockdev */
    ldr     r3, =0x9ff1b32c       /* register_blockdev */
    mov     lr, pc
    bx      r3
    pop     {r4, lr}
    ldr     r3, =0x9ff00b51       /* main | thumb */
    bx      r3
    .pool
