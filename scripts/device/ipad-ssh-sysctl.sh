#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== sysctl 里与 nand/ftl/boot 有关 =="
R 'sysctl -a 2>/dev/null | grep -iE "nand|ftl|vfl|bootargs|boot-args|chipid|geometr" | head -30'

echo
echo "== /dev 下全部节点 =="
R 'ls /dev | head -40'

echo
echo "== boot-args =="
R 'sysctl -n boot-args 2>/dev/null; nvram -p 2>/dev/null | head -20'
