#!/bin/bash
# Phase A4: full host test suite after patch-05 + patch-06, DWARF4, MIB header pre-generated.
cd "$HOME/iboot" || exit 1
OUT=/tmp/tests-linux
rm -rf "$OUT" /tmp/phase-a4.log
: > /tmp/phase-a4.log

# pre-generate the MIB header for every test (heap/ticket include <lib/mib.h>)
mkdir -p build/include/lib/mib
awk -f lib/mib/mib_gen_hdr.awk build/include/lib/mib lib/mib/mib.base >/dev/null 2>&1

HOST="clang -gdwarf-4"

TESTS="
tests/unittest-tests.mk
drivers/sha1/tests.mk
lib/blockdev/tests.mk
lib/cksum/tests.mk
lib/devicetree/tests.mk
lib/env/tests.mk
lib/fs/hfs/tests.mk
lib/heap/tests.mk
lib/heap/tests-debugging.mk
lib/libc/tests.mk
lib/libc/tests-release.mk
lib/lzss/tests.mk
lib/nvram/tests.mk
lib/syscfg/tests.mk
lib/devicetree/tests-fuzz.mk
lib/nvram/tests-fuzz.mk
lib/ticket/tests-fuzz.mk
lib/paint/tests.mk
sys/tests.mk
"

ok=0; fail=0; failed=""
for t in $TESTS; do
  log="/tmp/t4-$(echo "$t" | tr '/' '_').log"
  if make -f makefiles/test.mk TEST_MAKEFILE="$t" SRCROOT="$PWD" OBJROOT="$PWD" \
        SYMROOT="$PWD" TESTSDIR="$OUT" HOST_CC="$HOST" BUILD_OS=linux \
        DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL build > "$log" 2>&1; then
    ok=$((ok+1)); echo "BUILD OK   $t" >> /tmp/phase-a4.log
  else
    fail=$((fail+1)); failed="$failed $t"
    echo "BUILD FAIL $t :: $(grep -m1 -E 'error:|undefined reference' "$log" | cut -c1-140)" >> /tmp/phase-a4.log
  fi
done
echo "===== build: ok=$ok fail=$fail" >> /tmp/phase-a4.log

echo "===== run =====" >> /tmp/phase-a4.log
runok=0; runfail=0
for bin in $(find "$OUT" -maxdepth 2 -type f -perm -u+x); do
  case "$bin" in *.o|*.d|*.a) continue;; esac
  if ( cd "$(dirname "$bin")" && "./$(basename "$bin")" ) > /tmp/run-$(basename "$bin").log 2>&1; then
    runok=$((runok+1)); echo "RUN OK   $(basename "$bin")" >> /tmp/phase-a4.log
  else
    runfail=$((runfail+1)); echo "RUN FAIL $(basename "$bin") :: $(tail -3 /tmp/run-$(basename "$bin").log | tr '\n' ' ' | cut -c1-160)" >> /tmp/phase-a4.log
  fi
done
echo "===== run: ok=$runok fail=$runfail" >> /tmp/phase-a4.log
cat /tmp/phase-a4.log
