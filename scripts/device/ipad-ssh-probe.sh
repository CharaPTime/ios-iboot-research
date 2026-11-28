#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc,+3des-cbc -o LogLevel=ERROR"

echo "== 连接测试 =="
sshpass -p alpine ssh $SSHOPT root@$IP 'uname -a; echo ---; sw_vers 2>/dev/null; sysctl -n kern.osversion 2>/dev/null; sysctl -n hw.model 2>/dev/null' 2>&1 | head -12

echo
echo "== 磁盘节点 =="
sshpass -p alpine ssh $SSHOPT root@$IP 'ls -l /dev/disk* /dev/rdisk* 2>/dev/null | head -20' 2>&1 | head -25
