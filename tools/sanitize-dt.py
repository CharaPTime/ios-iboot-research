#!/usr/bin/env python3
"""
脱敏：把真机设备树导出里的序列号 / UUID / MAC / 唯一 ID 替换成占位符。
只处理 ipad34-dump/ioreg_dt.txt。
"""
import re, shutil, os

P = '/mnt/e/iOS/iboot-build/ipad34-dump/ioreg_dt.txt'
BAK = P + '.orig'

if not os.path.exists(BAK):
    shutil.copy2(P, BAK)

txt = open(P, encoding='latin1').read()

subs = [
    # 序列号
    (r'("IOPlatformSerialNumber"\s*=\s*")[A-Z0-9]+(")', r'\1REDACTED\2'),
    # UUID
    (r'("IOPlatformUUID"\s*=\s*")[0-9A-Fa-f-]{36}(")', r'\1REDACTED-UUID\2'),
    # 蓝牙 / WiFi MAC
    (r'("(?:local-mac-address|mac-address|bluetooth-local-mac-address)"\s*=\s*<)[0-9A-Fa-f ]+(>)',
     r'\1REDACTED\2'),
    (r'("(?:die-unique-id|controller-unique-id|package-assembly-code|manufacturer-id|die-chip-id|device-readid)"\s*=\s*)[^,\n]+',
     r'\1REDACTED'),
    (r'("(?:UniqueDeviceID|SerialNumber)"\s*=\s*")[0-9A-Za-z]+(")', r'\1REDACTED\2'),
]

count = 0
for pat, rep in subs:
    txt, n = re.subn(pat, rep, txt)
    count += n

# 兜底：任何 40 位十六进制（UDID 形态）与 12 位大写序列号形态
txt, n1 = re.subn(r'\b[0-9a-f]{40}\b', 'REDACTED-UDID', txt)
txt, n2 = re.subn(r'\b[A-Z]{4}[A-Z0-9]{7,9}\b', 'REDACTED-SERIAL', txt)
count += n1 + n2

open(P, 'w', encoding='latin1').write(txt)
print(f'脱敏替换 {count} 处')
print('备份:', BAK)
