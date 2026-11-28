#!/usr/bin/env python3
"""把 REST API 拿到的 keys 模板解析成 JSON"""
import json, re, sys

SRC = '/mnt/e/iOS/iboot-build/artifacts/rest-ipad34-10B329.json'
OUT = '/mnt/e/iOS/iboot-build/ipad34-keys.json'

d = json.load(open(SRC))
src = d['source']
print('=== 原始模板剩余部分 ===')
print(src[2400:])

kv = {}
for line in src.splitlines():
    m = re.match(r'\s*\|\s*([A-Za-z0-9]+)\s*=\s*(.*?)\s*$', line)
    if m:
        kv[m.group(1)] = m.group(2)

json.dump({'title': d['title'], 'values': kv}, open(OUT, 'w'), indent=1)
print('\n=== 解析出的字段 ===')
for k, v in kv.items():
    print(f'  {k:20s} {v}')
print('\nsaved ->', OUT)
