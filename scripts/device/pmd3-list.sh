#!/bin/bash
export PATH="$HOME/.local/bin:$PATH"
echo "== usbmux list 选项 =="
pymobiledevice3 usbmux list --help 2>&1 | head -20
echo
echo "== 尝试列出设备（USB）=="
timeout 25 pymobiledevice3 usbmux list 2>&1 | head -15
