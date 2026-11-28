#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
echo "== 所有 has_key 用法 =="
grep -rn "has_key" --include="*.SConscript" --include="SConstruct" --include="*.py" . | head -20
echo
python3 - <<'PY'
import os, re
root = os.path.expanduser('~/FreeiBoot-master')
changed = []
for dirpath, _, files in os.walk(root):
    for f in files:
        if not f.endswith(('.SConscript', '.py')) and f != 'SConstruct':
            continue
        p = os.path.join(dirpath, f)
        s = open(p, encoding='utf-8', errors='replace').read()
        if 'has_key' not in s:
            continue
        # env['ENV'].has_key("X")  ->  "X" in env['ENV']
        s2 = re.sub(r"(\S+?)\['ENV'\]\.has_key\((['\"][^'\"]+['\"])\)", r"\2 in \1['ENV']", s)
        s2 = re.sub(r"(\w+)\.has_key\((['\"][^'\"]+['\"])\)", r"\2 in \1", s2)
        if s2 != s:
            open(p, 'w', encoding='utf-8').write(s2)
            changed.append(p)
for c in changed:
    print('patched:', c.replace(root + '/', ''))
PY
