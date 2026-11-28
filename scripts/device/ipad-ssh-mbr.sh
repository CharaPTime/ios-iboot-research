#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== ioreg 是否存在 =="
R 'which ioreg; which dd; which gzip'

echo
echo "== 磁盘大小 / 分区 =="
R 'df -h | head -10; echo ---; sysctl -n hw.disknames 2>/dev/null; echo ---; ls /dev | grep -i disk | head'

echo
echo "== 读 MBR 前 512 字节 =="
R 'dd if=/dev/rdisk0 bs=512 count=1 2>/dev/null | xxd | head -20'
