#!/bin/bash
# Phase A2: build each host unit test individually (excluding the two that need
# the missing lib/mib/test-support.mk / macOS-only xcodebuild), then run them.
cd "$HOME/iboot" || exit 1
export HOST_CC=clang
OUT=/tmp/tests-linux
rm -rf "$OUT" /tmp/phase-a2.log
: > /tmp/phase-a2.log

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
"

ok=0; fail=0; failed_list=""
for t in $TESTS; do
  log="/tmp/test-$(echo "$t" | tr '/' '_').log"
  if make -f makefiles/test.mk TEST_MAKEFILE="$t" SRCROOT="$PWD" OBJROOT="$PWD" \
        SYMROOT="$PWD" TESTSDIR="$OUT" HOST_CC=clang \
        DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL build > "$log" 2>&1; then
    ok=$((ok+1)); echo "BUILD OK   $t" | tee -a /tmp/phase-a2.log
  else
    fail=$((fail+1)); failed_list="$failed_list $t"
    echo "BUILD FAIL $t" | tee -a /tmp/phase-a2.log
    echo "           $(grep -m2 -E 'error:|Error [0-9]|No such file' "$log" | head -2 | tr '\n' ' ')" | tee -a /tmp/phase-a2.log
  fi
done

echo "build: ok=$ok fail=$fail" | tee -a /tmp/phase-a2.log
echo "failed:$failed_list" | tee -a /tmp/phase-a2.log

echo "=== running ===" | tee -a /tmp/phase-a2.log
runok=0; runfail=0
for bin in $(find "$OUT" -type f -perm -u+x -name '*'); do
  case "$bin" in *.o|*.d) continue;; esac
  [ -x "$bin" ] || continue
  if out=$(cd "$(dirname "$bin")" && ./"$(basename "$bin")" 2>&1); then
    runok=$((runok+1)); echo "RUN OK   $bin" | tee -a /tmp/phase-a2.log
  else
    runfail=$((runfail+1)); echo "RUN FAIL $bin" | tee -a /tmp/phase-a2.log
    echo "$out" | tail -5 | sed 's/^/           /' | tee -a /tmp/phase-a2.log
  fi
done
echo "run: ok=$runok fail=$runfail" | tee -a /tmp/phase-a2.log
