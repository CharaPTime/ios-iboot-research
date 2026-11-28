#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 有没有 apt / dpkg =="
R 'which apt apt-get dpkg; echo ---; ls /var/lib/apt/lists 2>/dev/null | head -5'

echo
echo "== 已装包里找 ioreg / io =="
R 'dpkg -l 2>/dev/null | grep -iE "ioreg|adv-cmds|^ii  io " | head'
