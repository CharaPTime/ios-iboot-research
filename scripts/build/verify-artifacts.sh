#!/bin/bash
cd "$HOME/iboot" || exit 1
echo "== libDER present in tree? =="
find . -iname 'libDER*' | head -5 || true
echo
echo "== LLB objects =="
find build-fw/build/ipad2-LLB-DEBUG -name '*.o' | wc -l
echo "== sample object type =="
file build-fw/build/ipad2-LLB-DEBUG/apps/iBoot/boot.o
readelf -h build-fw/build/ipad2-LLB-DEBUG/apps/iBoot/boot.o | egrep 'Class|Machine|Type'
echo
echo "== static libs built =="
find build-fw/build -name '*.a' | sed 's|.*/lib-armv7-thumb-DEBUG/||' | sort
echo
echo "== build tree size =="
du -sh build-fw 2>/dev/null
echo
echo "== unresolved external dependency check (LLB link) =="
grep -oE "No rule to make target '[^']+'" /tmp/pass3.log | head -3
