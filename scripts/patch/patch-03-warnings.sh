#!/bin/bash
# Patch 03: the tree was built with Apple clang ~2015 under -Werror. clang 14 has
# extra -Wall warnings and Apple-specific flags, so demote warnings to warnings.
# Only touches the WSL build copy.
set -e
cd "$HOME/iboot"
if ! grep -q 'wsl-patch' makefiles/config.mk; then
python3 - <<'PY'
import re
p = 'makefiles/config.mk'
s = open(p).read()
anchor = '# Build host platform-specfic stuff here'
add = '''# [wsl-patch] clang 14 has extra -Wall warnings and no Apple driver flags
CWARNFLAGS		+=	-Wno-error -Wno-unused-but-set-variable -Wno-sometimes-uninitialized \\
				-Wno-parentheses-equality -Wno-unused-command-line-argument \\
				-Wno-unknown-warning-option -Wno-constant-conversion -Wno-unused-variable

'''
s = s.replace(anchor, add + anchor, 1)
open(p, 'w').write(s)
print('patched makefiles/config.mk')
PY
else
  echo "config.mk already patched"
fi
