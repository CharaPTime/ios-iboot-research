    .syntax unified
    .thumb
    .text
    .global _rb_safe
    .thumb_func
/* 安全桩：不写任何内存，直接返回请求的长度（假装读成功） */
_rb_safe:
    ldr     r0, [sp]          /* 第 5 个参数 len 在入口时的 [sp] */
    bx      lr

    .global _fail
    .thumb_func
_fail:
    movs    r0, #0
    subs    r0, #1
    bx      lr

    .pool
