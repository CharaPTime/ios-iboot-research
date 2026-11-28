#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== mtd_write / mtd_bdev_write =="
grep -n "mtd_write\|mtd_bdev_write" mtd.c | head
echo
sed -n '/^error_t mtd_write/,/^}/p' mtd.c | head -40
