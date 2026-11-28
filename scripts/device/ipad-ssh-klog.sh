#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 1) 用 bs=4096 读前 4KiB 并 base64 =="
R 'dd if=/dev/rdisk0 bs=4096 count=1 2>/dev/null | base64' | head -5

echo
echo "== 2) 内核日志里与 NAND/FTL 有关的行 =="
R 'dmesg 2>/dev/null | grep -iE "nand|ftl|vfl|wmr|ppn" | head -25' || echo "(dmesg 不可用)"

echo
echo "== 3) /var/log 里的系统日志 =="
R 'ls -l /var/log | head; grep -iE "nand|ftl" /var/log/system.log 2>/dev/null | head -10'
