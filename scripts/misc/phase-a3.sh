#!/bin/bash
# Phase A3: run the whole upstream host test suite (after patch-05) and report.
cd "$HOME/iboot" || exit 1
OUT=/tmp/tests-linux
rm -rf "$OUT" /tmp/phase-a3.log
: > /tmp/phase-a3.log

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
lib/paint/tests.mk
sys/tests.mk
lib/devicetree/tests-fuzz.mk
lib/nvram/tests-fuzz.mk
lib/ticket/tests-fuzz.mk
"

ok=0; fail=0; failed=""
for t in $TESTS; do
  log="/tmp/t3-$(echo "$t" | tr '/' '_').log"
  if make -f makefiles/test.mk TEST_MAKEFILE="$t" SRCROOT="$PWD" OBJROOT="$PWD" \
        SYMROOT="$PWD" TESTSDIR="$OUT" HOST_CC=clang \
        DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL build > "$log" 2>&1; then
    ok=$((ok+1)); echo "BUILD OK   $t" >> /tmp/phase-a3.log
  else
    fail=$((fail+1)); failed="$failed $t"
    echo "BUILD FAIL $t :: $(grep -m1 -E 'error:' "$log" | cut -c1-160)" >> /tmp/phase-a3.log
  fi
done
echo "===== build: ok=$ok fail=$fail" >> /tmp/phase-a3.log
echo "failed:$failed" >> /tmp/phase-a3.log

echo "===== run =====" >> /tmp/phase-a3.log
runok=0; runfail=0
for bin in $(find "$OUT" -maxdepth 2 -type f -perm -u+x); do
  case "$bin" in *.o|*.d|*.a) continue;; esac
  if ( cd "$(dirname "$bin")" && "./$(basename "$bin")" ) >> /tmp/phase-a3.log 2>&1; then
    runok=$((runok+1)); echo "RUN OK   $(basename "$bin")" >> /tmp/phase-a3.log
  else
    runfail=$((runfail+1)); echo "RUN FAIL $(basename "$bin")" >> /tmp/phase-a3.log
  fi
done
echo "===== run: ok=$runok fail=$runfail" >> /tmp/phase-a3.log
cat /tmp/phase-a3.log
