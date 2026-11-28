#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 清理设备上我们产生的临时文件 =="
R 'ls -l /tmp/dump 2>/dev/null; rm -rf /tmp/dump /tmp/ioreg_dt.txt; echo "已删除"; ls -l /tmp | head'

echo
echo "== 确认磁盘空间恢复 =="
R 'df -h / /private/var 2>/dev/null | head -4'
