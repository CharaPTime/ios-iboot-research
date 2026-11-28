#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
echo "== 与签名/证书/img3 相关的字符串引用 =="
grep -iE 'img3|shsh|pki|cert|sign|manifest|nonse|apnonce' "$A/ghidra_strrefs.txt" | head -30
