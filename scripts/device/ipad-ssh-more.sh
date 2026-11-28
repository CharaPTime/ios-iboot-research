#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== A) /dev/disk0 前 512B（缓冲设备）=="
R 'dd if=/dev/disk0 bs=512 count=1 2>/dev/null | base64' | head -3

echo
echo "== B) /dev/klog 前 16KiB 里的 NAND 行 =="
R 'dd if=/dev/klog bs=4096 count=4 2>/dev/null | strings 2>/dev/null | grep -iE "nand|ftl|vfl|ppn" | head -20'

echo
echo "== C) sysctl -a 全量里的 nand 相关 =="
R 'sysctl -a 2>/dev/null | head -60'
