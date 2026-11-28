#!/bin/bash
F=/mnt/e/iOS/iboot-build/artifacts/wiki/keys-9x.html
echo "== hrefs mentioning iPad2,1 =="
grep -o -E 'href="[^"]*IPad2,1[^"]*"' "$F" | sort -u | head -20
echo
echo "== hrefs mentioning iPad2 (any) =="
grep -o -E 'href="[^"]*[Ii]Pad2[^"]*"' "$F" | sort -u | head -20
echo
echo "== page name form: search for 'Keys' links =="
grep -o -E 'href="/wiki/[^"]*"' "$F" | sort -u | grep -i keys | head -20
