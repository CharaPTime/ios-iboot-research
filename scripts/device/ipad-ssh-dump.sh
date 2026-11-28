#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 设备端准备 =="
R 'mkdir -p /tmp/dump; dd if=/dev/rdisk0 of=/tmp/dump/mbr.bin bs=512 count=1 2>&1 | tail -1; dd if=/dev/rdisk0 of=/tmp/dump/first64m.img bs=1048576 count=64 2>&1 | tail -1; ls -l /tmp/dump'

OUT=/mnt/e/iOS/iboot-build/ipad34-dump
mkdir -p "$OUT"
echo
echo "== 拉回本地 =="
sshpass -p alpine scp $SSHOPT root@$IP:/tmp/dump/mbr.bin "$OUT/" 2>&1 | tail -2
sshpass -p alpine scp $SSHOPT root@$IP:/tmp/dump/first64m.img "$OUT/" 2>&1 | tail -2
ls -l "$OUT"
