#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/wiki/keys-9x.html
echo "== links for 13A344 (9.0 GM) =="
grep -o -E 'href="/wiki/[^"]*13A344[^"]*"' "$F" | sort -u | head -20
echo
echo "== links for 13G36 (9.3.5) =="
grep -o -E 'href="/wiki/[^"]*13G36[^"]*"' "$F" | sort -u | head -10
