#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 安装 iokittools（提供 ioreg）=="
R 'DEBIAN_FRONTEND=noninteractive apt-get install -y iokittools 2>&1 | tail -6'

echo
echo "== ioreg 是否可用 =="
R 'which ioreg; ioreg -h 2>&1 | head -5'
