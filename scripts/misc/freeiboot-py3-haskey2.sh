#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
import os, re
root = os.path.expanduser('~/FreeiBoot-master')
changed = []
for dirpath, _, files in os.walk(root):
    for f in files:
        if not (f.endswith('.SConscript') or f == 'SConstruct' or f.endswith('.py')):
            continue
        p = os.path.join(dirpath, f)
        s = open(p, encoding='utf-8', errors='replace').read()
        if 'has_key' not in s:
            continue
        s = re.sub(r"(\w+)\['MODULES'\]\.has_key\((\w+)\)", r"\2 in \1['MODULES']", s)
        s = re.sub(r"(\w+)\.has_key\((['\"][^'\"]+['\"])\)", r"\2 in \1", s)
        open(p, 'w', encoding='utf-8').write(s)
        changed.append(p)
for c in changed:
    print('patched:', c.replace(root + '/', ''))
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -25
