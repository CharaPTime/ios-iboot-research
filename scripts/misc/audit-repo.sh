#!/bin/bash
cd /mnt/e/iOS/iboot-build || exit 1
echo "== 1) 仓库文件类型分布（远端跟踪）=="
git ls-files | sed 's/.*\.//' | sort | uniq -c | sort -rn | head -12

echo
echo "== 2) 脚本数量 =="
echo "  .sh: $(git ls-files '*.sh' | wc -l)"
echo "  .py: $(git ls-files '*.py' | wc -l)"
echo "  .ps1: $(git ls-files '*.ps1' | wc -l)"

echo
echo "== 3) artifacts 里跟踪的 bin =="
git ls-files 'artifacts/*' | head -20
echo "  合计: $(git ls-files 'artifacts/*' | wc -l) 个, $(git ls-files -z 'artifacts/*' | xargs -0 du -cb 2>/dev/null | tail -1 | cut -f1) 字节"

echo
echo "== 4) 隐私检查：设备树里有没有序列号/ECID/MAC =="
F=ipad34-dump/ioreg_dt.txt
if [ -f "$F" ]; then
  for k in serial ECID "unique-id" "WiFi" "MAC" "die-unique-id" "controller-unique-id" "device-readid"; do
    n=$(grep -ic "$k" "$F" || true)
    echo "  $k: $n 处"
  done
  echo "  --- 抽样 ---"
  grep -iE '"(IOPlatformSerialNumber|IOPlatformUUID|IOPlatformECID|IODeviceTree.*serial)"' "$F" | head -3
fi

echo
echo "== 5) .gitignore 内容 =="
cat .gitignore

echo
echo "== 6) 敏感文件是否被误跟踪 =="
for f in .gh_token .gh_login .gh_poll.log; do
  git ls-files --error-unmatch "$f" > /dev/null 2>&1 && echo "  ⚠️ $f 被跟踪!" || echo "  ✅ $f 未跟踪"
done
