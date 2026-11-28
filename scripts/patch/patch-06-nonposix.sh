#!/bin/bash
# Patch 06: upstream bug for the Linux test path — tests/non-posix.o (the strlcpy/
# strlcat shim) is appended BEFORE the per-test makefile, and those makefiles use
# `TEST_SUPPORT_OBJS := ...`, which wipes it. Move the shim after the include.
# Only touches the WSL build copy.
set -e
cd "$HOME/iboot"
python3 - <<'PY'
p = 'makefiles/test.mk'
s = open(p).read()
if 'wsl-patch' in s:
    print('already patched')
    raise SystemExit
old = """ifeq ($(BUILD_OS),linux)
# iBoot assumes some BSDisms are available from the libc, but
# this isn't the case when building with Linux's libc, including
# the required prototypes in every .c file is somewhat of a dirty
# hack, but it gets the job done
COMMON_CFLAGS	+=	-include $(SRCROOT)/tests/include/non-posix.h
TEST_SUPPORT_OBJS	+=	tests/non-posix.o
endif"""
new = """ifeq ($(BUILD_OS),linux)
# [wsl-patch] keep the CFLAGS part here, but the object must be added AFTER the
# test makefile is included (those use TEST_SUPPORT_OBJS := which would wipe it)
COMMON_CFLAGS	+=	-include $(SRCROOT)/tests/include/non-posix.h
endif"""
assert old in s, 'linux block not found'
s = s.replace(old, new, 1)
anchor = 'include $(TEST_MAKEFILE)\n'
assert anchor in s
s = s.replace(anchor, anchor + """
ifeq ($(BUILD_OS),linux)
# [wsl-patch] BSD shims (strlcpy/strlcat) must be linked into every host test
TEST_SUPPORT_OBJS	+=	tests/non-posix.o
endif
""", 1)
open(p, 'w').write(s)
print('patched makefiles/test.mk')
PY
