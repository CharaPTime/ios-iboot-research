#!/bin/bash
# Patch 05: make the host test suite build on Linux
#  a) reconstruct the file that is missing from the leaked tree: lib/mib/test-support.mk
#  b) replace the macOS-only xcodebuild lookup in sys/tests.mk
#  c) extra warning relaxations for modern clang / Linux libc
# Only touches the WSL build copy.
set -e
cd "$HOME/iboot"

# --- a) lib/mib/test-support.mk -------------------------------------------------
cat > lib/mib/test-support.mk <<'EOF'
# [wsl-recon] Reconstruction of a file that is ABSENT from the leaked tree:
# lib/paint/tests.mk (and others) do `include lib/mib/test-support.mk`.
# Upstream Apple's version presumably wires MIB support objects and the generated
# mib_nodes.h into host tests; this is a minimal functional equivalent.

LOCAL_DIR := $(patsubst %/,%,$(dir $(lastword $(MAKEFILE_LIST))))

MIB_HDR_DIR := $(OBJROOT)/build/include/lib/mib

# The header is normally produced by the "headers" build pass; host tests have no
# such pass, so generate it at parse time.
$(shell mkdir -p $(MIB_HDR_DIR) && awk -f $(LOCAL_DIR)/mib_gen_hdr.awk $(MIB_HDR_DIR) $(LOCAL_DIR)/mib.base >/dev/null 2>&1)

TEST_SUPPORT_OBJS	+=	$(LOCAL_DIR)/mib.o
TEST_INCLUDES		+=	$(OBJROOT)/build/include $(LOCAL_DIR)
EOF

# --- b) sys/tests.mk: xcodebuild is macOS-only --------------------------------
python3 - <<'PY'
p = 'sys/tests.mk'
s = open(p).read()
if 'wsl-patch' not in s:
    s = s.replace(
        'HOST_SDKROOT_PATH := $(shell xcodebuild -version -sdk macosx.internal Path)',
        '# [wsl-patch] no xcodebuild on Linux\nHOST_SDKROOT_PATH := /usr')
    s = s.replace('-I$(HOST_SDKROOT_PATH)/usr/local/include', '-I$(HOST_SDKROOT_PATH)/local/include')
    open(p, 'w').write(s)
    print('patched sys/tests.mk')
PY

# --- c) warning relaxations ---------------------------------------------------
python3 - <<'PY'
p = 'makefiles/config.mk'
s = open(p).read()
extra = ('\t\t\t\t-Wno-format -Wno-implicit-function-declaration -Wno-void-pointer-to-int-cast \\\n'
         '\t\t\t\t-Wno-int-conversion -Wno-pointer-sign -Wno-unused-but-set-variable\n')
if 'Wno-int-conversion' not in s:
    s = s.replace('\t\t\t\t-Wno-unknown-warning-option -Wno-constant-conversion -Wno-unused-variable\n',
                  '\t\t\t\t-Wno-unknown-warning-option -Wno-constant-conversion -Wno-unused-variable \\\n' + extra)
    open(p, 'w').write(s)
    print('patched config.mk (extra warnings)')
PY

echo "patch-05 done"
