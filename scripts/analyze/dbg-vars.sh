#!/bin/bash
cd "$HOME/iboot" || exit 1
make -f makefiles/test.mk TEST_MAKEFILE=lib/blockdev/tests.mk SRCROOT="$PWD" OBJROOT="$PWD" \
     SYMROOT="$PWD" TESTSDIR=/tmp/tests-dbg HOST_CC="clang -gdwarf-4" \
     DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL -p 2>/dev/null | grep -E '^TEST_SUPPORT_OBJS|^TEST_OBJS|^BUILT_OBJS' | head -6
