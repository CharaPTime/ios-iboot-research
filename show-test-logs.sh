#!/bin/bash
for f in /tmp/t3-lib_blockdev_tests.mk.log /tmp/t3-lib_env_tests.mk.log /tmp/t3-lib_paint_tests.mk.log; do
  echo "########## $f"
  tail -25 "$f"
  echo
done
