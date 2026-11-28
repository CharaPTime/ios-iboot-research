#!/usr/bin/env python3
"""修正：gdb 组优先于 qemu-run（qemu-gdb-* 归 gdb）"""
import os, re, shutil

SCRIPTS = '/mnt/e/iOS/iboot-build/scripts'
moved = 0
qemu = os.path.join(SCRIPTS, 'qemu-run')
gdb = os.path.join(SCRIPTS, 'gdb')
os.makedirs(gdb, exist_ok=True)
for f in list(os.listdir(qemu)):
    if f.startswith('qemu-gdb') or f.startswith('gdb-'):
        shutil.move(os.path.join(qemu, f), os.path.join(gdb, f))
        moved += 1
print(f'把 {moved} 个 qemu-gdb 脚本移到 gdb/')
print('qemu-run:', len(os.listdir(qemu)), ' gdb:', len(os.listdir(gdb)))
