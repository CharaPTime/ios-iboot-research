#!/bin/bash
# Patch 04: platform/generic/platform_info.S defines its own "symbol" macro with
# cctools' $0/$1 argument syntax; rewrite for GNU as / clang integrated assembler.
# Only touches the WSL build copy.
set -e
cd "$HOME/iboot"
python3 - <<'PY'
p = 'platform/generic/platform_info.S'
s = open(p).read()
old = """\t.macro\tsymbol
\t.global $0
\t.set $0 , $1
\t.endmacro"""
new = """\t.macro\tsymbol name, value
\t.global \\name
\t.set \\name , \\value
\t.endmacro"""
if old not in s:
    raise SystemExit("pattern not found")
open(p, 'w').write(s.replace(old, new, 1))
print("patched platform_info.S")
PY
