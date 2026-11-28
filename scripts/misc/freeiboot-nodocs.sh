#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'SConstruct'
s = open(p).read()
old = '''# Documentation
docs = henv.Doxygen("Doxyfile")
Alias("docs", docs)'''
new = '''# Documentation (disabled: Python3 Doxygen builder incompatible)
# docs = henv.Doxygen("Doxyfile")
# Alias("docs", docs)'''
assert old in s, 'doxygen anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('docs step disabled')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -25
