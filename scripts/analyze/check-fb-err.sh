#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== stderr =="
cat "$A/fb-err.txt" 2>/dev/null | head -20
echo "== log 头 =="
head -20 "$A/fb.log" 2>/dev/null
echo "== log 行数 =="
wc -l "$A/fb.log" 2>/dev/null
