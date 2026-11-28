#!/bin/bash
IP=192.168.31.129
SSHOPT="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 \
 -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa \
 -o KexAlgorithms=+diffie-hellman-group1-sha1 -o Ciphers=+aes128-cbc -o LogLevel=ERROR"
R() { sshpass -p alpine ssh $SSHOPT root@$IP "$@" 2>&1; }

echo "== 导出 IODeviceTree =="
R 'ioreg -p IODeviceTree -l -w 0 > /tmp/ioreg_dt.txt 2>&1; wc -l /tmp/ioreg_dt.txt'

OUT=/mnt/e/iOS/iboot-build/ipad34-dump
mkdir -p "$OUT"
sshpass -p alpine scp $SSHOPT root@$IP:/tmp/ioreg_dt.txt "$OUT/" 2>&1 | tail -1
echo "本地: $(wc -l < "$OUT/ioreg_dt.txt" 2>/dev/null) 行"

echo
echo "== 含 page-bytes/block-pages/ce 的行（设备端预览）=="
R 'grep -iE "page-bytes|block-pages|logical-page-size|page-bits|ce-blocks|spare-bytes|device-readid|ftl-ver" /tmp/ioreg_dt.txt | head -20'
