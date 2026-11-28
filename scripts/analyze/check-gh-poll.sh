#!/bin/bash
sleep 2
echo "== 轮询日志 =="
cat /mnt/e/iOS/iboot-build/.gh_poll.log 2>/dev/null || echo "(还没有输出)"
echo
echo "== 进程 =="
if pgrep -af github-poll-token > /dev/null; then
  pgrep -af github-poll-token
else
  echo "轮询进程不在（可能已成功或已退出）"
fi
echo
echo "== token 是否已保存 =="
if [ -f /mnt/e/iOS/iboot-build/.gh_token ]; then
  echo "已保存（长度 $(wc -c < /mnt/e/iOS/iboot-build/.gh_token)）"
  cat /mnt/e/iOS/iboot-build/.gh_login 2>/dev/null && echo
else
  echo "尚未保存"
fi
