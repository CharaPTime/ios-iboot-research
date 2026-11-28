#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 源列表 =="
R 'cat /etc/apt/sources.list 2>/dev/null; ls /etc/apt/sources.list.d/ 2>/dev/null'

echo
echo "== apt-get update（限时 90 秒）=="
R 'timeout 90 apt-get update 2>&1 | tail -8'

echo
echo "== 搜 ioreg =="
R 'apt-cache search ioreg 2>/dev/null | head; apt-cache search "^io" 2>/dev/null | head -5'
