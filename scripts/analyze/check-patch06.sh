#!/bin/bash
echo "== patch state =="
sed -n '38,70p' "$HOME/iboot/makefiles/test.mk"
echo
echo "== link line (blockdev) =="
grep -m1 "HOST_LD" -A2 /tmp/t4-lib_blockdev_tests.mk.log | tail -2 | cut -c1-400
echo
echo "== does link include non-posix.o? =="
grep -c "non-posix.o" /tmp/t4-lib_blockdev_tests.mk.log
